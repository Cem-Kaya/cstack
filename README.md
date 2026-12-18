# cems-stack

Opinionated agent skills for keeping codebases clean, declarative, and easy to
change. Inspired by [tstack](https://github.com/t3dotgg/tstack),
[pstack](https://github.com/backnotprop/pstack), and
[gstack](https://github.com/garrytan/gstack).

## Skills

| Skill | Trigger | What it does |
| --- | --- | --- |
| [`archclean`](skills/archclean/SKILL.md) | `archclean` / `arch clean` | Audits DRY, single-place declarative constants and behaviors, resistance to band-aid patches, and module barriers. |

## Usage

Say the trigger phrase in any session (or invoke directly with `$archclean` in
Codex / `/archclean` in Claude Code):

- `archclean`: read-only architectural audit of the current diff or subsystem
- `arch clean the billing module`: scope the audit to a specific module
- `archclean fix`: apply minimal structural fixes for confirmed findings and
  verify behavior

## Install

Install with the skills CLI:

```sh
npx skills add Cem-Kaya/cems-stack
```

Or copy `skills/archclean` into your agent's skills directory (for example
`~/.agents/skills`, `$CODEX_HOME/skills`, or `~/.claude/skills`) and start a
fresh session.
