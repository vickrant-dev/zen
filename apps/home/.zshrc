# Shell
autoload -Uz compinit && compinit
setopt AUTO_CD HIST_IGNORE_ALL_DUPS

# Tools
eval "$(starship init zsh)"
eval "$(mise activate zsh)"

# PATH: one entry, no repeats
export PATH="$HOME/.local/bin:$PATH"

# Aliases
alias ls='eza --icons=always'
alias ll='eza -l --icons=always'
alias la='eza -la --icons=always'
alias grep='rg'


# Added by Antigravity CLI installer
export PATH="/home/vickrant/.local/bin:$PATH"

# XAMPP MySQL Start
alias xampp-mysql-start='sudo xampp start && sudo /opt/lampp/bin/mysql -u root'
alias xampp-mysql-stop='sudo xampp stop'

# Mount HDD Storage
alias mount-hdd-storage='sudo mount /dev/sda1 /mnt/HDD_Storage && sudo chown -R "$USER":"$USER" /mnt/HDD_Storage'
