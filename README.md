# git-author-log

A small Git command that works like `git log --since / --until`, but it uses the **author date**, not the committer date.

```bash
git author-log --since="2026-12-01 00:00" --until="2026-12-15 00:00" --oneline
```

`--after` and `--before` also work. They mean the same as `--since` and `--until`, like in `git log`.

## Why I made this

I am learning Git step by step. One day I was reading my commit history with `--since` and `--until`, and I noticed something: Git always used the committer date. I wanted to search by the author date.

I did not find a ready option for this in `git log`. There is `--author-date-order`, but it only changes the order. It does not filter. So I made my own small command.

## Two dates in one commit

Every commit has two dates:

- **Author date:** when the work was first written.
- **Committer date:** when this commit object was created.

Most of the time they are the same. But `git commit --amend` and `git rebase` make a new commit. The author date normally stays the same, and the committer date changes.

You can see both dates inside a commit:

```console
$ git cat-file -p HEAD
tree 4b825dc642cb6eb9a060e54bf8d69288fbee4904
author Denis <d@e.com> 1796115600 +0300
committer Denis <d@e.com> 1797930000 +0300

Old work, new commit
```

The long numbers are Unix timestamps: seconds since 1 January 1970.

## See the problem

Make a commit in an empty test repo. The author date is 1 December, but the committer date is 22 December:

```bash
GIT_AUTHOR_DATE="2026-12-01 12:00:00 +0300" \
GIT_COMMITTER_DATE="2026-12-22 12:00:00 +0300" \
git commit --allow-empty -m "Old work, new commit"
```

Now ask Git for commits after 20 December:

```console
$ git log --since="2026-12-20 00:00" --format="%s | author: %as | committer: %cs"
Old work, new commit | author: 2026-12-01 | committer: 2026-12-22
```

I asked Git two questions in my test repo. Both answers are wrong. The work from 1 December is in the list after 20 December, but it is not in the list before 2 December:

![Terminal: git log --since="2026-12-20 00:00" lists the work from 1 December, and git log --until="2026-12-02 00:00" prints nothing. Both answers are wrong because git log uses the committer date.](docs/images/problem.png)

The work is from 1 December, but Git still shows it. With my command, the result is empty:

```console
$ git author-log --since="2026-12-20 00:00"
```

I asked my command the same two questions. Now both answers are right:

![Terminal: git author-log --since="2026-12-20 00:00" prints nothing, and git author-log --until="2026-12-02 00:00" lists the work from 1 December. Both answers are right because git author-log uses the author date.](docs/images/solution.png)

## How it works

1. `git rev-parse --since="2 weeks ago"` changes a date into a timestamp. So I did not need to write my own date reader.
2. `git log --format='%at %H'` prints the author date and the hash of every commit.
3. `awk` keeps only the commits between my two dates.
4. The hashes go back to `git log --no-walk --stdin`. This shows only those commits, so options like `--oneline` and `--stat` still work.

Git also has a nice trick: if a program in my `PATH` has the name `git-author-log`, I can run it as `git author-log`.

## Install

You need Git and Bash.

```bash
mkdir -p ~/.local/bin
cp git-author-log ~/.local/bin/
chmod +x ~/.local/bin/git-author-log
```

`~/.local/bin` must be in your `PATH`. Then try:

```bash
git author-log -h
```

## Tests

```bash
./test.sh
```

The test makes a temporary repo with fake dates, checks the results, and then deletes the repo. It does not touch your own repos.

The most important test is commit `C`. It has an old author date but a new committer date. The command must skip it and still find the older commit `B` behind it.

## Limits

- **It reads the full history.** Author dates can be out of order, so the command cannot stop at the first old commit. It can be slow in very big repos.
- **Write the time too.** If you write only `2026-12-01`, Git adds the current time of day, not 00:00. Normal `git log` does the same. It is safer to write `"2026-12-01 00:00"`.
- **Wrong dates give no error.** Git reads a word like `banana` as "now".
- **The order is the normal `git log` order.** Commits are not sorted by author date.
- **No `--graph` and no file paths.** `--graph` does not work together with `--no-walk`.
- **`--first-parent` and `--not` have no effect.** To leave out the commits of a branch, use a range. Ranges like `main..dev` work.
- **A value after a space works only for some options.** These options can take their value as the next argument: `-n`, `-S`, `-G`, `--max-count`, `--skip`, `--author`, `--committer`, `--grep`, `--format`, `--date` and `--diff-filter`. For other options, write the value without a space, for example `--encoding=UTF-8`.

## What I learned

- The difference between the author date and the committer date
- Why amend and rebase change one date but not the other
- How to look inside a commit object with `git cat-file`
- How to add my own command to Git
- How to test date problems with `GIT_AUTHOR_DATE` and `GIT_COMMITTER_DATE`

## License

MIT. See [LICENSE](LICENSE).
