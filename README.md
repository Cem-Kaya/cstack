# cstack

Opinionated agent skills for keeping codebases clean, declarative, and easy to
change. Inspired by [tstack](https://github.com/t3dotgg/tstack),
[pstack](https://github.com/backnotprop/pstack), and
[gstack](https://github.com/garrytan/gstack).

## Skills

| Skill | Trigger | What it does |
| --- | --- | --- |
| [`archclean`](skills/archclean/SKILL.md) | `archclean` / `arch clean` | Audits DRY, single-place declarative constants and behaviors, resistance to band-aid patches, and module barriers. |
| [`windows-private-test`](skills/windows-private-test/SKILL.md) | `private Windows testing` | Runs Windows UI tests in an isolated Sandbox on an inactive desktop and checks cleanup. |

## Usage

Use a trigger phrase or invoke the installed skill directly.

- `archclean`: read-only architectural audit of the current diff or subsystem
- `arch clean the billing module`: scope the audit to a specific module
- `archclean fix`: apply minimal structural fixes for confirmed findings and
  verify behavior
- `$windows-private-test` runs a Windows UI test without switching the active
  desktop. The included runner needs Windows Sandbox and PowerShell 7.

## Install

Install with the skills CLI:

```sh
npx skills add Cem-Kaya/cstack
```

Or copy the desired folder from `skills/` into your agent's skills directory (for example
`~/.agents/skills`, `$CODEX_HOME/skills`, or `~/.claude/skills`) and start a
fresh session.
