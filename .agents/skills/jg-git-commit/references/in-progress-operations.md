# Staging during an operation in progress

Read this file when step 3 finds `MERGE_HEAD`, `CHERRY_PICK_HEAD` or `REVERT_HEAD`, unmerged files, or another operation in `git status --long`.

Do not unstage files. Do not split the commit. The index holds the result of the operation. If you unstage a file, Git drops the changes of the other side or removes a conflict entry.

- Stop and tell the user if `git status --long` shows "rebase in progress", "You are in the middle of an am session", "Cherry-pick currently in progress", or "Revert currently in progress".
- Run `git status --porcelain=v2`. A line that starts with `u` shows an unmerged file. You can resolve the file only if all these conditions are true:
    - The line starts with `u UU N...` or `u AA N...`.
    - Each mode on the line is `100644`, `100755`, or `000000`.
    - `git diff --no-relative` does not show `Binary files differ` for the file.
- Ask the user how to resolve all other unmerged files. Git cannot find conflict markers in these files. `git add --resolved` and the checks below stage these files without a warning. Stage each of these files only after the user resolves it: `git add -- <path>`.
- With Git 2.56 or later, stage the files that you can resolve with `git add --resolved -- <paths>`.
- With older Git, check those files and stage them:

```bash
git diff --check -- path/to/file1 path/to/file2
git add -- path/to/file1 path/to/file2
```

- Stage the files only if `git diff --check` finds no "leftover conflict marker" line. Ignore whitespace warnings from the other branch.
- Then, with any Git version, run `git diff --name-only --no-relative` and `git ls-files --others --exclude-standard`. They list edits in other files. Skip the files that are still unmerged.
- Show these paths to the user. Ask if they belong to the commit. Stage only the approved paths with `git add -- <paths>`.
- Git quotes some paths, for example paths with non-ASCII characters. `git add` fails for a quoted path. Ask the user about these files.

Then continue with step 4 of `SKILL.md`. Step 5 commits with `git commit --no-edit`.
