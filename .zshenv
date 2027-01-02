# Ubuntu's /etc/zsh/zshrc runs compinit before .zshrc adds zsh-completions to fpath. Both then rebuild
# ~/.zcompdump on every start (~0.6 s), because each finds a different number of completion files.
skip_global_compinit=1
