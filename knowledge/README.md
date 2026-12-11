# Saru's fix guides

Saru finds the guide that matches a problem, or an error in a command's output, and follows
its steps. Each guide is one Markdown file about one kind of problem.

| Folder | What it holds |
|--------|---------------|
| `general_linux/` | guides for any Linux PC |
| `parkee/` | guides for PARKEE's applications, plus `profile.md` (git-ignored: this repository is public) |
| `_templates/` | `guide.md` and `profile.md` to copy |

## Add a guide

1. Copy `_templates/guide.md` into the right folder and name it after the symptom, such as
   `parkee/gate-controller-offline.md`.
2. Put the exact error messages, service names, log paths and ports on the `Keywords:` line.
   Saru finds guides by those words.
3. Keep read-only checks before fixes, and end with `## Undo notes`.
4. Keep it under about 2,600 characters: Saru reads no further.
5. Run `python3 -m unittest discover -s tests`. The tests check every guide's format and that
   no guide suggests a command Saru's guardrails block.

## Add an application

Make a folder named after the application, and copy `_templates/profile.md` into it as
`profile.md`. Saru reads every profile at the start of each session (up to 1,500
characters each), so it knows the application before the first question.

Not loaded: `README.md` files, and files or folders whose names start with `_` or `.`.
