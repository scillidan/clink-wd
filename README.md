# clink-wd

A [Clink](https://chrisant996.github.io/clink) plugin base on [TheCheerfulDev/warp-wd](https://github.com/TheCheerfulDev/warp-wd).

Authors: DeepSeek-V4.1-Flash🧙, Hy4-preview🧙, scillidan🤡

## Install

```cmd
scoop bucket add scripts https://github.com/scillidan/scoop-scripts
scoop install scripts/clink-wd
```

## Usage

| Command | Description |
| :- | :- |
| `wd add [point] [path]` | add cwd (or path) as a point |
| `wd <point>` | jump to a point |
| `wd list` | list all points |
| `wd fzf` | pick a point with fzf and jump to it |
| `wf` | alias for `wd`; with no arguments opens fzf |
| `wd help` | show all commands |

`fzf.height` controls the picker height. These settings are shared with [clink-fzf](https://github.com/chrisant996/clink-fzf) / clink-gizmos.