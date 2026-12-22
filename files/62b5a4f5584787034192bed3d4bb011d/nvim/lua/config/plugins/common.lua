return {
	{
		"folke/tokyonight.nvim",
		cond = not vim.g.vscode,
		lazy = false,
		priority = 1000,
		config = function()
			vim.cmd([[colorscheme tokyonight-storm]])
		end,
	},
	{
		"nvim-lualine/lualine.nvim",
		cond = not vim.g.vscode,
		dependencies = { "nvim-tree/nvim-web-devicons" },
		config = true,
	},
	{
		"lukas-reineke/indent-blankline.nvim",
		main = "ibl",
		opts = {},
	},
	{
		"goolord/alpha-nvim",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		config = function()
			require("alpha").setup(require("alpha.themes.startify").config)
		end,
	},
	{
		"f-person/git-blame.nvim",
		opts = {
			enabled = false,
		},
		cmd = { "GitBlameToggle" },
	},
	{
		"voldikss/vim-floaterm",
		init = function()
			vim.g.floaterm_autoclose = 1
			vim.g.floaterm_autoinsert = 1
			vim.g.floaterm_keymap_toggle = "<c-t>"

			-- Disable Tmux Navigator bindings in floaterm to allow native key usage
			vim.api.nvim_create_autocmd("FileType", {
				pattern = "floaterm",
				callback = function(event)
					local opts = { buffer = event.buf, silent = true }
					local keys = { "<C-h>", "<C-j>", "<C-k>", "<C-l>", "<C-\\>" }
					for _, key in ipairs(keys) do
						vim.keymap.set("t", key, key, opts)
						vim.keymap.set("n", key, "<Nop>", opts)
					end
				end,
			})
		end,
	},
	{
		"nvim-telescope/telescope.nvim",
		dependencies = { "nvim-lua/plenary.nvim" },
		keys = {
			{ "<leader>ff", "<cmd>Telescope find_files<cr>", desc = "查找文件" },
			{ "<leader>fg", "<cmd>Telescope live_grep<cr>", desc = "全局搜索" },
			{ "<leader>fb", "<cmd>Telescope buffers<cr>", desc = "查找缓冲区" },
			{ "<leader>fs", "<cmd>Telescope grep_string<cr>", desc = "搜索当前单词" },
			{ "<leader>fy", "<cmd>Telescope registers<cr>", desc = "查看寄存器" },
			{ "<leader>fr", "<cmd>Telescope resume<cr>", desc = "恢复上次搜索" },
		},
	},
	{
		"google/vim-searchindex",
	},
	{
		"nvim-neo-tree/neo-tree.nvim",
		branch = "main",
		dependencies = {
			"nvim-lua/plenary.nvim",
			"nvim-tree/nvim-web-devicons",
			"MunifTanjim/nui.nvim",
			"stevearc/dressing.nvim",
		},
		opts = {
			filesystem = {
				follow_current_file = {
					enabled = true,
				},
				window = {
					mappings = {
						["E"] = "system_open",
						["I"] = "run_command",
						["/"] = "",
						["z"] = "",
						["od"] = "vidir",
						["oa"] = "avante_add_files",
						["Y"] = "copy_filename",
					},
				},
				commands = {
					system_open = function(state)
						local node = state.tree:get_node()
						local path = node:get_id()
						if vim.fn.has("macunix") ~= 0 then
							vim.fn.jobstart({ "open", path }, { detach = true })
						elseif vim.fn.has("win32") ~= 0 then
							vim.fn.jobstart({ "cmd", "/c", "explorer", path }, { detach = true })
						elseif vim.fn.has("wsl") ~= 0 then
							vim.fn.jobstart({ "wsl-open", path }, { detach = true })
						elseif vim.fn.has("unix") ~= 0 then
							vim.fn.jobstart({ "xdg-open", path }, { detach = true })
						end
					end,
					run_command = function(state)
						local node = state.tree:get_node()
						local path = node:get_id()
						vim.api.nvim_input(": " .. path .. "<Home>")
					end,
					avante_add_files = function(state)
						local node = state.tree:get_node()
						local filepath = node:get_id()
						local relative_path = require("avante.utils").relative_path(filepath)

						local sidebar = require("avante").get()

						local open = sidebar:is_open()
						-- 确保 avante 侧边栏已打开
						if not open then
							-- 自动打开存在bug，如果neo-tree边栏关闭会导致avante也一起关闭，然后报错
							return
						end

						sidebar.file_selector:add_selected_file(relative_path)

						-- 删除 neo tree 缓冲区
						if not open then
							sidebar.file_selector:remove_selected_file("neo-tree filesystem [1]")
						end
					end,
					vidir = function(state)
						local node = state.tree:get_node()
						local path = node:get_id()
						-- 如果是文件，则获取其所在目录
						if node.type == "file" then
							path = vim.fn.fnamemodify(path, ":h")
						end
						-- 使用 Oil Lua API 避免命令行解析问题
						require("oil").open_float(path)
					end,
					copy_filename = function(state)
						local node = state.tree:get_node()
						local filepath = node:get_id()
						local filename = node.name
						local modify = vim.fn.fnamemodify

						local results = {
							filename,
							modify(filepath, ":."),
							filepath,
						}

						vim.ui.select({
							"1. Filename: " .. results[1],
							"2. Path relative to CWD: " .. results[2],
							"3. Absolute path: " .. results[3],
						}, { prompt = "Choose to copy to clipboard:" }, function(choice)
							if choice then
								local i = tonumber(choice:sub(1, 1))
								local result = results[i]
								vim.fn.setreg('"', result)
								vim.fn.setreg("+", result)
								vim.notify("Copied: " .. result)
							end
						end)
					end,
				},
			},
		},
		keys = {
			{ "<leader>n", "<cmd>Neotree toggle<cr>", desc = "切换文件树" },
		},
	},
	{
		"lewis6991/gitsigns.nvim",
		cond = not vim.g.vscode,
		config = true,
	},
	{
		"sindrets/diffview.nvim",
		cond = not vim.g.vscode,
		cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewToggleFiles", "DiffviewFocusFiles", "DiffviewFileHistory" },
		keys = {
			{
				"<leader>gd",
				function()
					if next(require("diffview.lib").views) == nil then
						vim.cmd("DiffviewOpen")
					else
						vim.cmd("DiffviewClose")
					end
				end,
				desc = "切换 AI 修改对比",
			},
			{
				"<leader>gh",
				function()
					if next(require("diffview.lib").views) == nil then
						vim.cmd("DiffviewFileHistory %")
					else
						vim.cmd("DiffviewClose")
					end
				end,
				desc = "查看当前文件历史",
			},
		},
		config = true,
	},
	{
		"karb94/neoscroll.nvim",
		opts = {
			mappings = {
				"<C-u>",
				"<C-d>",
				"zz",
			},
		},
	},
	{
		"stevearc/aerial.nvim",
		dependencies = {
			"nvim-treesitter/nvim-treesitter",
			cond = not vim.g.vscode,
			"nvim-tree/nvim-web-devicons",
		},
		config = true,
		keys = {
			{ "<leader>ae", "<cmd>AerialToggle!<CR>", desc = "切换代码大纲" },
		},
	},
	{
		"iamcco/markdown-preview.nvim",
		cond = not vim.g.vscode,
		cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
		build = "cd app && yarn install",
		init = function()
			vim.g.mkdp_filetypes = { "markdown" }
		end,
		ft = { "markdown" },
	},
	{
		"weirongxu/plantuml-previewer.vim",
		cond = not vim.g.vscode,
		dependencies = {
			"tyru/open-browser.vim",
		},
		cmd = { "PlantumlOpen", "PlantumlToggle" },
	},
	{
		"christoomey/vim-tmux-navigator",
		lazy = false,
		enabled = vim.fn.has("unix") ~= 0,
		cond = vim.env.TMUX ~= nil,
		cmd = {
			"TmuxNavigateLeft",
			"TmuxNavigateDown",
			"TmuxNavigateUp",
			"TmuxNavigateRight",
			"TmuxNavigatePrevious",
		},
		keys = {
			{ "<c-h>", "<cmd><C-U>TmuxNavigateLeft<cr>", desc = "tmux 左窗口" },
			{ "<c-j>", "<cmd><C-U>TmuxNavigateDown<cr>", desc = "tmux 下窗口" },
			{ "<c-k>", "<cmd><C-U>TmuxNavigateUp<cr>", desc = "tmux 上窗口" },
			{ "<c-l>", "<cmd><C-U>TmuxNavigateRight<cr>", desc = "tmux 右窗口" },
			{ "<c-\\>", "<cmd><C-U>TmuxNavigatePrevious<cr>", desc = "tmux 上个窗口" },
		},
	},
	{
		"swaits/zellij-nav.nvim",
		lazy = true,
		event = "VeryLazy",
		cond = vim.env.ZELLIJ ~= nil,
		keys = {
			{ "<c-h>", "<cmd>ZellijNavigateLeft<cr>", silent = true, desc = "zellij 左窗口" },
			{ "<c-j>", "<cmd>ZellijNavigateDown<cr>", silent = true, desc = "zellij 下窗口" },
			{ "<c-k>", "<cmd>ZellijNavigateUp<cr>", silent = true, desc = "zellij 上窗口" },
			{ "<c-l>", "<cmd>ZellijNavigateRight<cr>", silent = true, desc = "zellij 右窗口" },
		},
		opts = {},
	},
	{
		"rhysd/committia.vim",
		ft = "gitcommit",
		init = function()
			vim.g.committia_open_only_vim_starting = 1
		end,
	},
	{
		"Valloric/ListToggle",
		event = { "VeryLazy" },
	},
	{
		"chrisbra/Recover.vim",
	},
	{
		"JuanZoran/Trans.nvim",
		init = function()
			if vim.fn.has("win32") == 0 or vim.g.sqlite_clib_path ~= nil then
				return
			end

			local dirs = { vim.fn.fnamemodify(vim.v.progpath, ":p:h") }
			vim.list_extend(dirs, vim.split(vim.env.PATH or "", ";", { plain = true, trimempty = true }))
			local python = vim.fn.exepath("python")
			if python ~= "" then
				table.insert(dirs, vim.fn.fnamemodify(vim.fn.resolve(python), ":p:h") .. "/DLLs")
			end
			for _, dir in ipairs(dirs) do
				local dll = dir .. "/sqlite3.dll"
				if vim.fn.filereadable(dll) == 1 then
					local ffi = require("ffi")
					ffi.cdef("int sqlite3_initialize(void);")
					local lib = ffi.load(dll)
					local result = lib.sqlite3_initialize()
					assert(result == 0, "sqlite3_initialize failed for " .. dll .. ": " .. result)
					-- Keep the initialized DLL loaded until sqlite.lua uses it.
					package.loaded["trans.sqlite_clib"] = lib
					vim.g.sqlite_clib_path = dll
					break
				end
			end
		end,
		build = function()
			require("Trans").install()
		end,
		keys = {
			{ "<C-t>", "<Cmd>Translate<CR>", mode = { "v" }, desc = "翻译选中文本" },
		},
		dependencies = { "kkharji/sqlite.lua" },
		opts = {
			frontend = {
				default = {
					auto_play = false,
					animation = {
						open = false, -- 'fold', 'slid'
						close = false,
						interval = 0,
					},
				},
			},
		},
	},
	{
		"voldikss/vim-browser-search",
		keys = {
			{ "<leader>gg", "<Plug>SearchNormal", desc = "在浏览器中搜索" },
			{ "<leader>gg", "<Plug>SearchVisual", mode = { "v" }, desc = "在浏览器中搜索选中文本" },
		},
	},
	{
		"bronson/vim-trailing-whitespace",
		cmd = { "FixWhitespace" },
	},
	{ "echasnovski/mini.operators", version = "*", config = true },
	{
		"vim-scripts/VisIncr",
	},
	{
		"easymotion/vim-easymotion",
		init = function()
			vim.g.EasyMotion_do_mapping = 0
			vim.keymap.set({ "n", "v" }, "f", "<Plug>(easymotion-bd-f)", { silent = true })
			vim.keymap.set({ "n", "v" }, "<leader>j", "<Plug>(easymotion-j)", { silent = true })
			vim.keymap.set({ "n", "v" }, "<leader>k", "<Plug>(easymotion-k)", { silent = true })
		end,
	},
	{
		"tpope/vim-repeat",
	},
	{
		"kylechui/nvim-surround",
		event = "VeryLazy",
		config = true,
	},
	{
		"dyng/ctrlsf.vim",
	},
	{
		"mg979/vim-visual-multi",
		cond = not vim.g.vscode,
		init = function()
			vim.g.VM_theme = "olive"
			vim.g.VM_leader = "\\"
			vim.g.VM_maps = { ["Select All"] = "\\a" }
		end,
	},
	{
		"simnalamburt/vim-mundo",
	},
	{
		"kana/vim-textobj-indent",
		dependencies = {
			"kana/vim-textobj-user",
		},
	},
	{
		"junegunn/vim-easy-align",
		keys = {
			{ "ga", "<Plug>(EasyAlign)", mode = { "n", "x" }, desc = "快速对齐" },
		},
	},
	{
		"hedyhli/markdown-toc.nvim",
		ft = "markdown",
		cmd = { "Mtoc" },
		config = true,
	},
	{
		"lambdalisue/suda.vim",
		enabled = vim.fn.has("unix") ~= 0,
	},
	{
		"romgrk/barbar.nvim",
		cond = not vim.g.vscode,
		dependencies = {
			"lewis6991/gitsigns.nvim", -- OPTIONAL: for git status
			"nvim-tree/nvim-web-devicons", -- OPTIONAL: for file icons
		},
		init = function()
			vim.g.barbar_auto_setup = false
		end,
		opts = {},
		commit = "337ecfadb8bf005050990bf2f624dc4fc828dabd", -- Neovim 0.13 support; not yet tagged
	},
	{ "simeji/winresizer" },
	{
		"gbprod/yanky.nvim",
		dependencies = { "nvim-telescope/telescope.nvim" },
		opts = {
			system_clipboard = {
				sync_with_ring = false,
			},
		},
		config = function(_, opts)
			require("yanky").setup(opts)
			require("telescope").load_extension("yank_history")
		end,
	},
	{
		"johmsalas/text-case.nvim",
		dependencies = { "nvim-telescope/telescope.nvim" },
		config = function()
			require("textcase").setup({})
			require("telescope").load_extension("textcase")
		end,
		keys = {
			"ga", -- Default invocation prefix
			{ "ga.", "<cmd>TextCaseOpenTelescope<CR>", mode = { "n", "x" }, desc = "Telescope" },
		},
		cmd = {
			-- NOTE: The Subs command name can be customized via the option "substitude_command_name"
			"Subs",
			"TextCaseOpenTelescope",
			"TextCaseOpenTelescopeQuickChange",
			"TextCaseOpenTelescopeLSPChange",
			"TextCaseStartReplacingCommand",
		},
		-- If you want to use the interactive feature of the `Subs` command right away, text-case.nvim
		-- has to be loaded on startup. Otherwise, the interactive feature of the `Subs` will only be
		-- available after the first executing of it or after a keymap of text-case.nvim has been used.
		lazy = false,
	},
	{
		"rcarriga/nvim-notify",
		cond = not vim.g.vscode,
		config = function()
			vim.notify = require("notify")
		end,
	},
	{
		"stevearc/oil.nvim",
		cond = not vim.g.vscode,
		---@module 'oil'
		---@type oil.SetupOpts
		opts = {},
		dependencies = { "nvim-tree/nvim-web-devicons" },
		cmd = { "Oil" },
	},
	{
		"notaduck/auto-create-dirs.nvim",
		opts = {},
	},
	{
		"cajames/copy-reference.nvim",
		opts = {},
		keys = {
			{ "<leader>cp", "<cmd>CopyReference<cr>", mode = { "n", "v" }, desc = "Copy reference to clipboard" },
		},
	},
	{
		"kkew3/jieba.vim",
		version = "v2.1.0",
		build = ":call jieba_vim#install()",
		init = function()
			vim.g.jieba_vim_lazy = 1
			vim.g.jieba_vim_keymap = 1
		end,
	},
	{
		"fei6409/log-highlight.nvim",
		cond = not vim.g.vscode,
		event = "BufReadPost",
		opts = {
			extension = { "log" },
			filename = {},
			pattern = {},
			keyword = {
				error = {
					"[E]",
					"[F]",
				},
				warning = {
					"[W]",
				},
				info = {
					"[I]",
				},
				debug = {
					"[D]",
					"[T]",
				},
				pass = {
					"[P]",
				},
			},
		},
		config = function(_, opts)
			require("log-highlight").setup(opts)

			-- 线程 ID (TID) 专属 12 色调色板
			local tid_palette = {
				"#bb9af7", -- 紫色
				"#7dcfff", -- 青蓝
				"#ff9e64", -- 暖橙
				"#9ece6a", -- 浅绿
				"#7aa2f7", -- 亮蓝
				"#e0af68", -- 琥珀金
				"#f7768e", -- 珊瑚粉
				"#b4f9f8", -- 水绿
				"#ff757f", -- 浅玫红
				"#c0caf5", -- 薰衣草
				"#2ac3de", -- 天蓝
				"#1abc9c", -- 绿松石
			}

			local function hash_str(str)
				local hash = 0
				for i = 1, #str do
					hash = (hash * 31 + str:byte(i)) % 1000000
				end
				return hash
			end

			local function apply_log_highlight()
				if vim.bo.filetype ~= "log" and vim.fn.expand("%:e") ~= "log" then
					return
				end

				-- 1. 基础消息级别染色（从级别标签到行尾全段：包含模块/文件/行号/函数名/正文）
				vim.cmd([===[
					syn match LogMsgError   /\[[EF]\].*$/ containedin=ALL
					syn match LogMsgWarning /\[W\].*$/   containedin=ALL
					syn match LogMsgInfo    /\[I\].*$/   containedin=ALL
					syn match LogMsgDebug   /\[[DT]\].*$/ containedin=ALL
					syn match LogMsgPass    /\[P\].*$/   containedin=ALL

					syn match LogTagError   /\[[EF]\]/ containedin=ALL
					syn match LogTagWarning /\[W\]/   containedin=ALL
					syn match LogTagInfo    /\[I\]/   containedin=ALL
					syn match LogTagDebug   /\[[DT]\]/ containedin=ALL
					syn match LogTagPass    /\[P\]/   containedin=ALL

					hi def link LogMsgError   DiagnosticError
					hi def link LogMsgWarning DiagnosticWarn
					hi def link LogMsgInfo    DiagnosticInfo
					hi def link LogMsgDebug   DiagnosticHint
					hi def link LogMsgPass    DiagnosticOk

					hi def link LogTagError   ErrorMsg
					hi def link LogTagWarning WarningMsg
					hi def link LogTagInfo    Directory
					hi def link LogTagDebug   Special
					hi def link LogTagPass    DiagnosticOk
				]===])

				-- 2. 线程 ID 采样与性能保护机制
				-- 保护 1：超大文件（> 50MB）跳过扫描，防止卡顿
				local file_size = vim.fn.getfsize(vim.fn.expand("%"))
				if file_size > 50 * 1024 * 1024 then
					return
				end

				local bufnr = vim.api.nvim_get_current_buf()
				local line_count = vim.api.nvim_buf_line_count(bufnr)
				-- 保护 2：仅采样前 5000 行（主工作线程/线程池通常在启动前几千行即完全出现，耗时 < 1ms）
				local sample_limit = math.min(line_count, 5000)
				local lines = vim.api.nvim_buf_get_lines(bufnr, 0, sample_limit, false)
				local unique_tids = {}

				for _, line in ipairs(lines) do
					for tid in line:gmatch("%[tid ([^%]]+)%]") do
						if not unique_tids[tid] then
							unique_tids[tid] = true
						end
					end
				end

				local tid_list = {}
				for tid in pairs(unique_tids) do
					table.insert(tid_list, tid)
				end
				table.sort(tid_list)

				-- 保护 3：最多注册 24 个高频线程规则，保障极速平滑滚动
				local max_rules = math.min(#tid_list, 24)
				for i = 1, max_rules do
					local tid = tid_list[i]
					local color = tid_palette[((i - 1) % #tid_palette) + 1]
					local group_name = "LogTid_" .. hash_str(tid)

					-- 动态注册高亮组与加粗强调
					vim.api.nvim_set_hl(0, group_name, { fg = color, bold = true })

					-- 语法匹配覆盖到该特定 tid 标签
					local escaped_tid = vim.fn.escape(tid, "/\\^$.*[]~")
					local syn_cmd = string.format("syn match %s /\\[tid %s\\]/ containedin=ALL", group_name, escaped_tid)
					vim.cmd(syn_cmd)
				end
			end

			vim.api.nvim_create_autocmd({ "FileType", "BufReadPost", "BufEnter" }, {
				pattern = { "log", "*.log" },
				callback = apply_log_highlight,
			})

			apply_log_highlight()
		end,
	},
}
