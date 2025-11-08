-- =========================================
-- init.lua : packer.nvim + LSP + 補完 + etc
-- =========================================

vim.lsp.set_log_level("ERROR")

-- ======================
-- パッケージ管理 (packer)
-- ======================
vim.cmd [[packadd packer.nvim]]

require('packer').startup(function(use)
  -- packer 本体
  use 'wbthomason/packer.nvim'

  -- DAP
  use 'mfussenegger/nvim-dap'

  -- カラースキーム
  use 'joshdick/onedark.vim'

  -- LSP & 補完
  use 'neovim/nvim-lspconfig'
  use 'mfussenegger/nvim-jdtls'  -- Java専用LSPプラグイン
  use 'hrsh7th/nvim-cmp'
  use 'hrsh7th/cmp-nvim-lsp'
  use 'hrsh7th/cmp-buffer'
  use 'hrsh7th/cmp-cmdline'
  use 'hrsh7th/cmp-path'
  use 'L3MON4D3/LuaSnip'
  use 'saadparwaiz1/cmp_luasnip'

  -- 補助
  use 'windwp/nvim-autopairs'
  use 'tpope/vim-surround'
  use 'dense-analysis/ale'
  use {
    'prettier/vim-prettier',
    run = 'yarn install --frozen-lockfile --production',
    config = function()
      vim.g['prettier#autoformat'] = 0
      vim.g['prettier#autoformat_require_pragma'] = 0
    end
  }

  -- Copilot
  use {
    'github/copilot.vim',
    config = function()
      vim.g.copilot_no_tab_map = true
      vim.api.nvim_set_keymap("i", "<C-J>", 'copilot#Accept("<CR>")',
        { silent = true, expr = true })
    end
  }

  -- Rust (rustaceanvim)
  use {
    "mrcjkb/rustaceanvim",
    version = "^5",
    ft = { "rust" },
  }
end)

-- カラースキーム
vim.cmd [[colorscheme onedark]]

-- ======================
-- Rust設定
-- ======================
vim.g.rustaceanvim = {
  server = {
    on_attach = function(_, bufnr)
      local opts = { buffer = bufnr, noremap = true, silent = true }
      
      vim.keymap.set("n", "K", function()
        vim.cmd("RustLsp hover actions")
      end, opts)

      vim.keymap.set("n", "<Leader>a", function()
        vim.cmd("RustLsp codeAction")
      end, opts)

      vim.keymap.set("n", "<Leader>rr", function()
        vim.cmd("RustLsp runnables")
      end, opts)
      
      vim.keymap.set("n", "<Leader>rd", function()
        vim.cmd("RustLsp debuggables")
      end, opts)
    end,
  },
}

-- ======================
-- nvim-cmp の設定
-- ======================
local cmp = require('cmp')
local luasnip = require('luasnip')

cmp.setup({
  snippet = {
    expand = function(args) 
      luasnip.lsp_expand(args.body) 
    end,
  },
  mapping = cmp.mapping.preset.insert({
    ['<Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_next_item()
      elseif luasnip.expand_or_jumpable() then
        luasnip.expand_or_jump()
      else
        fallback()
      end
    end, { 'i', 's' }),
    
    ['<S-Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_prev_item()
      elseif luasnip.jumpable(-1) then
        luasnip.jump(-1)
      else
        fallback()
      end
    end, { 'i', 's' }),
    
    ['<CR>'] = cmp.mapping.confirm({ select = true }),
    ['<C-Space>'] = cmp.mapping.complete(),
  }),
  sources = cmp.config.sources({
    { name = 'nvim_lsp' },
    { name = 'buffer' },
    { name = 'path' },
  }),
})

-- ======================
-- LSP設定ヘルパー関数
-- ======================
local function setup_lsp(server, config)
  -- Neovim 0.11以降のvim.lsp.config対応
  local ok_new, mod_new = pcall(function()
    return vim.lsp.config and vim.lsp.config[server]
  end)
  
  if ok_new and mod_new and type(mod_new.setup) == "function" then
    mod_new.setup(config)
    return
  end
  
  -- 旧式(lspconfig)にフォールバック
  local ok_old, mod_old = pcall(require, "lspconfig")
  if ok_old and mod_old[server] and type(mod_old[server].setup) == "function" then
    mod_old[server].setup(config)
    return
  end
  
  vim.notify("LSP server '" .. server .. "' not found or invalid setup()", vim.log.levels.WARN)
end

-- ======================
-- 各言語のLSP設定
-- ======================

-- Python (Pyright)
setup_lsp("pyright", {
  settings = {
    python = {
      analysis = {
        diagnosticMode = "openFilesOnly",
        autoSearchPaths = true,
        useLibraryCodeForTypes = true,
      }
    }
  }
})

-- C# (OmniSharp)
setup_lsp("omnisharp", {
  cmd = {"omnisharp", "--languageserver", "--hostPID", tostring(vim.fn.getpid())},
})

-- TypeScript/JavaScript
setup_lsp("ts_ls", {})

-- Go
setup_lsp("gopls", {
  settings = {
    gopls = {
      analyses = {
        unusedparams = true,
        shadow = true,
      },
      staticcheck = true,
      gofumpt = true,
    },
  },
})

-- ======================
-- Java (JDTLS) - nvim-jdtlsを使用
-- ======================
local function setup_jdtls()
  local jdtls = require('jdtls')
  
  local jdtls_path = "/opt/homebrew/Cellar/jdtls/1.50.0/libexec"
  local config_path = jdtls_path .. "/config_mac_arm"
  local workspace_path = vim.fn.expand("~") .. "/workspace_java"
  local launcher_path = jdtls_path .. "/plugins/org.eclipse.equinox.launcher_1.7.0.v20250519-0528.jar"
  
  -- プロジェクト名に基づいたワークスペース
  local project_name = vim.fn.fnamemodify(vim.fn.getcwd(), ':p:h:t')
  local project_workspace = workspace_path .. '/' .. project_name
  vim.fn.mkdir(project_workspace, "p")
  
  local config = {
    cmd = {
      'java',
      '-Declipse.application=org.eclipse.jdt.ls.core.id1',
      '-Dosgi.bundles.defaultStartLevel=4',
      '-Declipse.product=org.eclipse.jdt.ls.core.product',
      '-Dlog.protocol=true',
      '-Dlog.level=ALL',
      '-Xms1g',
      '-Xmx2G',
      '--add-modules=ALL-SYSTEM',
      '--add-opens', 'java.base/java.util=ALL-UNNAMED',
      '--add-opens', 'java.base/java.lang=ALL-UNNAMED',
      '-jar', launcher_path,
      '-configuration', config_path,
      '-data', project_workspace,
    },
    root_dir = jdtls.setup.find_root({'.git', 'mvnw', 'gradlew', 'pom.xml', 'build.gradle'}),
    settings = {
      java = {
        configuration = {
          runtimes = {
            {
              name = "JavaSE-21",
              path = "/opt/homebrew/opt/openjdk@21",
            }
          }
        }
      }
    },
    init_options = {
      bundles = {}
    },
  }
  
  jdtls.start_or_attach(config)
end

-- Javaファイルを開いた時のみJDTLSをセットアップ
vim.api.nvim_create_autocmd("FileType", {
  pattern = "java",
  callback = setup_jdtls,
})

-- ======================
-- その他設定
-- ======================
require('nvim-autopairs').setup{}

-- キーマップ
vim.keymap.set('i', 'jk', '<Esc>', { noremap = true, silent = true })

vim.keymap.set("n", "gf", function()
  local file = vim.fn.expand("<cfile>")
  if file == "" then
    print("No file under cursor")
    return
  end
  vim.cmd("edit " .. vim.fn.fnameescape(file))
end, { noremap = true, silent = true })

-- Black コマンド
vim.api.nvim_create_user_command("Black", function()
  vim.cmd("write")
  vim.cmd("!black %")
  vim.cmd("edit")
end, {})

-- HTML ファイルは prettier を無効化
vim.api.nvim_create_autocmd("FileType", {
  pattern = "html",
  callback = function()
    vim.opt_local.formatexpr = ""
  end,
})

-- ======================
-- テンプレート挿入系
-- ======================
local function define_template_command(name, template)
  vim.api.nvim_create_user_command(name, function()
    vim.api.nvim_put(vim.split(template, '\n'), 'l', true, true)
  end, {})
end

define_template_command("InsertHTML", [[
<!doctype html>
<html lang="ja">
<head>
  <link href="../css/tech_universal.css" rel="stylesheet" />
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title></title>
</head>
<body>
  <header><h2></h2></header>
  <h2></h2>
  <div class="main-content" id="main-content"></div>
</body>
</html>
]])

define_template_command("InsertHls", [[
<video id="video" controls></video>

<script src="https://cdn.jsdelivr.net/npm/hls.js@latest"></script>
<script>
  const video = document.getElementById('video');
  const m3u8Url = 'path/to/your/video.m3u8';

  if (Hls.isSupported()) {
    const hls = new Hls();
    hls.loadSource(m3u8Url);
    hls.attachMedia(video);
    hls.on(Hls.Events.MANIFEST_PARSED, function () {
      video.play();
    });
  } else if (video.canPlayType('application/vnd.apple.mpegurl')) {
    video.src = m3u8Url;
    video.addEventListener('loadedmetadata', function () {
      video.play();
    });
  } else {
    alert('このブラウザはm3u8再生をサポートしていません。');
  }
</script>
]])

vim.api.nvim_create_user_command("InsertLogTemp", function()
  vim.cmd("InsertHls")
end, {})

define_template_command("DummyHeader", [[
User-Agent: Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:139.0) Gecko/20100101 Firefox/139.0
Accept: */*
Accept-Language: ja,en-US;q=0.7,en;q=0.3
Accept-Encoding: gzip, deflate, br, zstd
Referer: https://creative.xlirdr.com/
Origin: https://creative.xlirdr.com
DNT: 1
Sec-GPC: 1
Connection: keep-alive
Sec-Fetch-Dest: empty
Sec-Fetch-Mode: cors
Sec-Fetch-Site: same-site
Priority: u=4
Pragma: no-cache
Cache-Control: no-cache
TE: trailers
]])

define_template_command("Gomain", [[
package main

import (
  "fmt"
)

func main() {

}
]])

define_template_command("InsertDockerTemp", [[
FROM golang:1.24 AS builder
WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download
COPY . .

RUN CGO_ENABLED=1 GOOS=linux go build -o app main.go

FROM gcr.io/distroless/cc-debian12
WORKDIR /app

COPY --from=builder /app/app .
COPY templates ./templates
COPY public ./public
COPY app.db ./app.db

ENV PORT=8080
EXPOSE 8080

CMD ["./app"]])

