# Chrome DevTools for agents (`chrome-devtools-mcp`): Guide

Written against **v1.17.0** (December 2026). Upstream: https://github.com/ChromeDevTools/chrome-devtools-mcp

---

## 1. What it is

`chrome-devtools-mcp` is the Chrome DevTools team's official tool for letting an AI agent
**control and inspect a real Chrome browser**. Claude can open pages, click and type, read
the console and network traffic, run JavaScript, take screenshots, record performance
traces, run Lighthouse, take heap snapshots and more. These are the same capabilities you
use in DevTools by hand. Under the hood it uses **Puppeteer** for automation, which
waits for actions to finish so they're reliable, and the **DevTools frontend** for
performance insights.

It comes in three forms:

| Form | What it is | When Claude uses it |
|---|---|---|
| **MCP server** (`chrome-devtools`) | About 70 tools exposed to Claude directly (`navigate_page`, `click`, `take_snapshot`, `performance_start_trace` and others) | Interactive work inside a session: "open my app and find out why the button does nothing" |
| **CLI** (`chrome-devtools <tool> …`) | The same tools as shell commands, backed by a daemon that keeps the browser alive between commands | Shell scripts, repeatable checks, CI-style smoke tests, and running it without MCP |
| **Skills** (8) | Instructions that teach Claude *how* to use the tools well | Loaded automatically when the task matches |

### Skills

| Skill | Teaches Claude to |
|---|---|
| `chrome-devtools` | Debug and automate pages with the MCP tools |
| `chrome-devtools-cli` | Use the CLI and write shell scripts with it |
| `a11y-debugging` | Audit and fix accessibility |
| `cookie-debugging` | Debug cookies, sessions and auth |
| `debug-optimize-lcp` | Diagnose and improve Largest Contentful Paint |
| `inspect-in-devtools` | Inspect elements and handle DevTools comments |
| `memory-leak-debugging` | Find memory leaks with heap snapshots |
| `troubleshooting` | Fix MCP-to-Chrome connection problems |

### Tool groups (MCP and CLI)

| Group | Tools |
|---|---|
| Navigation | `list_pages`, `new_page`, `navigate_page` (url, back, reload), `select_page`, `close_page`, `wait_for` |
| Input | `click`, `click_at`, `fill`, `fill_form`, `type_text`, `press_key`, `hover`, `drag`, `upload_file`, `handle_dialog` |
| Inspection | `take_snapshot` (accessibility tree with element `uid`s, which is how Claude "sees" the page), `take_screenshot`, `evaluate_script`, `get_css_styles` |
| Console and network | `list_console_messages`, `get_console_message` (stack traces are source-mapped), `list_network_requests`, `get_network_request`, `mock_network`, `remove_network_mock`, `set_logpoints` |
| Performance | `performance_start_trace`, `performance_stop_trace`, `performance_analyze_insight`, `lighthouse_audit`, `screencast_start` and `screencast_stop` |
| Emulation | `emulate` (CPU and network throttling, geolocation, dark mode and so on), `resize_page` |
| Memory | `take_heapsnapshot`, `compare_heapsnapshots`, retainers, dominators, duplicate strings and more |
| Other | Extensions, PWAs, WebAuthn, WebMCP and DevTools comments |

---

## 2. What's installed in this repo

| Where | What |
|---|---|
| `.claude/settings.json` | Declares the `chrome-devtools-plugins` marketplace and enables `chrome-devtools-mcp@chrome-devtools-plugins` at **project scope**. This gives you the MCP server and all 8 skills on any machine that opens this repo. |
| `scripts/setup-chrome-devtools.sh` | Per-machine step: installs the **CLI** globally (`npm i chrome-devtools-mcp@latest -g`) and copies the `chrome-devtools-cli` skill to `~/.claude/skills/`. These are the manual steps from the upstream README. |

**On your own computer**, run once:

```bash
./scripts/setup-chrome-devtools.sh
```

Then open the repo with `claude` and accept the plugin trust prompt. Check with `/skills`
and `/mcp`. You should see `chrome-devtools`.

Requirements: Node.js LTS, npm, and Chrome stable (or Chrome for Testing).

> If you had previously added the MCP server by hand (`claude mcp add chrome-devtools …`),
> remove it with `claude mcp remove chrome-devtools` so the plugin's copy doesn't clash with it.

---

## 3. Using it from Claude Code (MCP)

Just ask in plain English. Claude starts Chrome the first time it needs it.

```
Check the performance of http://localhost:3000 and tell me the top 3 fixes.
Open localhost:3000/login, sign in as test@example.com / hunter2, and tell me why it redirects back to /login.
Load the dashboard, list every console error and failed network request, and fix them.
Run a Lighthouse audit on the landing page and fix the accessibility issues.
Emulate a slow 4G mobile phone and measure LCP on the home page.
Take a heap snapshot, click "Load more" 10 times, take another, and look for a memory leak.
Mock GET /api/user to return 500 and check that the error UI renders.
```

How Claude works a page: `navigate_page` → `take_snapshot` (gets `uid`s like `uid=1_2 button "Save"`)
→ `click` / `fill` with that uid → check the result with `list_console_messages`,
`list_network_requests` or `take_screenshot`.

### First test prompt

```
Check the performance of https://developers.chrome.com
```

---

## 4. Using the CLI

```bash
chrome-devtools list_pages
chrome-devtools new_page "http://localhost:3000"
chrome-devtools take_snapshot 1                     # element uids
chrome-devtools click 1 "1_2"
chrome-devtools fill 1 "1_5" "hello@example.com"
chrome-devtools press_key 1 "Enter"
chrome-devtools evaluate_script "() => document.title" --pageId 1
chrome-devtools list_console_messages 1 --types error
chrome-devtools list_network_requests 1 --resourceTypes fetch
chrome-devtools take_screenshot 1 --fullPage true --filePath shot.png
chrome-devtools <tool> --help                        # options for any tool
chrome-devtools stop                                 # stop the daemon and browser
```

- The daemon starts on its own and the browser stays open between commands. Use
  `chrome-devtools start …` only to change startup flags.
- Required arguments are positional and optional ones are `--flags`. Add `--output-format=json` for scripts.
- Calls time out after 180 seconds. Pass `--rpc-timeout=5m` for long traces.

Example smoke test for a project:

```bash
#!/usr/bin/env bash
set -e
chrome-devtools new_page "http://localhost:3000" >/dev/null
errors=$(chrome-devtools list_console_messages 1 --types error --output-format=json)
echo "$errors" | grep -q '"msgid"' && { echo "Console errors found"; echo "$errors"; exit 1; }
chrome-devtools stop
```

---

## 5. Useful configuration flags

Pass these to the server (in an MCP config) or to `chrome-devtools start`:

| Flag | Use |
|---|---|
| `--headless` | No visible window. This is the CLI default. In MCP, a visible window is often nicer locally. |
| `--isolated` | Use a temporary, clean profile, so no cookies or logins leak in. |
| `--userDataDir <dir>` | Use a persistent profile, so logins survive between runs. |
| `--browserUrl http://127.0.0.1:9222` / `--autoConnect` | Attach to a Chrome you already have open (start Chrome with `--remote-debugging-port=9222`). Great for debugging while you're logged in. |
| `--executablePath <path>` / `--channel canary` | Choose a different Chrome. |
| `--viewport 390x844` | Set the starting viewport size. |
| `--slim` | Load only the basic tools, which uses less context. |
| `--category-<name>=false` | Turn off a whole tool group, for example memory or extensions. |
| `--allowedUrlPattern` / `--blockedUrlPattern` | Limit which URLs the browser may load. |
| `--no-usage-statistics` | Opt out of Google's usage statistics, which are **on by default**. |
| `--no-performance-crux` | Don't send trace URLs to Google's CrUX API. |
| `--chromeArg=--no-sandbox` | Needed **only** when running as root in a container. Don't use it on your own computer. |

To change flags for the project plugin, add your own MCP entry instead. For example:

```bash
claude mcp add chrome-devtools --scope project -- npx -y chrome-devtools-mcp@latest --isolated --no-usage-statistics
```

(Disable the plugin's copy first so there's only one `chrome-devtools` server.)

---

## 6. Privacy and safety

- Claude can read and change **everything** in the browser it controls. Use `--isolated`
  or a dedicated profile, and don't point it at your logged-in banking or email profile.
- Google collects usage statistics by default. Opt out with `--no-usage-statistics` or
  by setting `CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS=1`.
- Performance tools may send page URLs to the CrUX API. Use `--no-performance-crux` for
  private or internal URLs.
- Skills match a specific version. After `npm i -g chrome-devtools-mcp@latest`, re-run
  `scripts/setup-chrome-devtools.sh` so the CLI skill matches the CLI.

---

## 7. Troubleshooting

| Problem | Fix |
|---|---|
| "Chrome does not start as root" | You're in a root container. Use `--chromeArg=--no-sandbox` there, or run as a normal user. |
| Chrome not found | Install Chrome stable, or pass `--executablePath`. |
| Tools missing in Claude | `/mcp` to check the server. `/plugin` to confirm it's enabled. Restart Claude Code. |
| Plugin clone fails behind a firewall | Use `claude mcp add chrome-devtools --scope user npx chrome-devtools-mcp@latest` instead. |
| Long trace times out (CLI) | `--rpc-timeout=5m` |
| Anything else | Ask Claude to "use the chrome-devtools troubleshooting skill". |

---

## 8. Using it together with oh-my-claudecode

The two fit together well. **OMC decides *what* gets done and checks it. Chrome DevTools
gives those agents eyes and hands in a real browser.** OMC's sub-agents (executor, verifier,
qa-tester, designer, debugger) can call the `chrome-devtools` tools, so browser checks become
part of the evidence OMC needs before it calls something done.

### Recipes

**Build a web app and prove it works in a browser**

```
autopilot build a habit-tracker web app (Vite + React + localStorage).
Done when: the dev server runs, and using chrome-devtools you can add a habit,
mark it done, reload, and it persists, with zero console errors and no failed requests.
```

Autopilot's QA and Validation phases use the browser checks as their pass/fail evidence.

**Verify a feature end to end**

```
/oh-my-claudecode:verify the signup flow on localhost:5173 using chrome-devtools:
fill the form, submit, confirm redirect to /welcome, and no console errors.
```

**Persist until a page is clean**

```
ralph: fix every console error and failed network request on http://localhost:3000
(use chrome-devtools list_console_messages / list_network_requests to check)
```

**Performance work**

```
ralph: get LCP on http://localhost:3000 under 2.5s on emulated slow 4G mobile.
Use chrome-devtools performance traces and the debug-optimize-lcp skill; measure before and after.
```

For sustained metric work, `/oh-my-claudecode:hillclimb` with a Lighthouse or LCP target
records a before/after measurement for each change.

**Accessibility pass**

```
/team 2:executor "audit and fix accessibility on all pages in projects/shop using chrome-devtools lighthouse_audit and the a11y-debugging skill"
```

**Debug a UI bug with competing hypotheses**

```
/oh-my-claudecode:trace the "Save" button sometimes does nothing on /settings. Reproduce in chrome-devtools, check console, network and event listeners.
```

**Visual QA against a design**

```
take a chrome-devtools screenshot of /pricing at 1440 and 390 widths, then
/oh-my-claudecode:visual-verdict against designs/pricing.png
```

**Memory leak**

```
deep-analyze memory growth on the dashboard: use chrome-devtools heap snapshots before and after 20 tab switches and the memory-leak-debugging skill.
```

### Tips for using both

1. **Put the browser check in the "done when".** OMC's verify loops rely on concrete
   checks, and "no console errors plus this user flow works in chrome-devtools" is a great
   one for front-end work.
2. **Start the dev server first**, or tell autopilot the command (`npm run dev`, port).
   Chrome DevTools only drives the browser. It doesn't start your app.
3. **Use `--isolated`** for repeatable QA runs, so state from earlier runs doesn't leak in.
4. **Use the CLI in scripts** (`projects/<name>/scripts/smoke.sh`) so `/verify` and
   `ralph` can rerun the same check every time. Put the command in the project's `CLAUDE.md`.
5. **Watch context size.** Snapshots and traces are large. Ask for specific checks
   rather than "dump everything", or use `--slim` for simple automation.
6. **One browser per session.** In `/team` runs, have one agent own browser checks,
   or give each worker its own page so they don't fight over page 1.
