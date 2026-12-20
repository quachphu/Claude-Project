# projects/

Put each project in its own folder here, e.g. `projects/todo-api/`.

Every project inherits the repo-wide setup: the oh-my-claudecode plugin and
`.claude/CLAUDE.md` from the repo root. A project can add its own `CLAUDE.md`
with stack, commands and conventions, and Claude Code reads it when you work
in that folder.

Quick start for a new project:

```
mkdir projects/<name> && cd projects/<name>
claude
> /deep-interview "what I want to build"     # if the idea is still vague
> /autopilot "build <clear description>"      # when you know what you want
```

See `../docs/OMC-GUIDE.md` for the full workflow guide.
