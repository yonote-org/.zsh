# Homebrew Enhancement Functions
#
# This file provides convenient aliases and functions for Homebrew package management,
# including interactive and automatic update/upgrade workflows.

# Interactive brew update and upgrade with user confirmation
brewuu() {
  brew update
  brew outdated --verbose | tee /dev/tty | read

  echo ""
  echo "Going to run 'brew upgrade'"

  if read -q "?Do you want to proceed? (y/n)"; then
    echo ''
    brew upgrade -y
    printf "\n\033[0;34m==>\033[0m $(tput bold)brew update && brew upgrade$(tput sgr0) executed\033[0;32m successfully\033[0m\n\n"
  fi
}

# Shorten a cask version for display: drop build numbers, as
# _brew_normalize_version does, but keep a pre-release suffix (-beta.2, -rc.1).
# Display only: brew-autoupdate compares versions with _brew_normalize_version.
_brew_display_version() {
  local version="${${1%%,*}%%+*}"
  if [[ "${version:l}" == *-(alpha|beta|rc|pre|preview|dev|nightly|canary)([^a-z]*|) ]]; then
    print -r -- "$version"
  else
    _brew_normalize_version "$version"
  fi
}

# Print a titled, one-per-line list of packages from `brew outdated --verbose`
# output. Cask versions are shown without build numbers, unless that would hide
# the difference; formula lines are printed as they are.
# Prints nothing when the list is empty.
# Usage: _brew_print_package_list <title> <list>
_brew_print_package_list() {
  local title="$1" list="$2" line name from to clean_from clean_to
  local -a match mbegin mend
  [[ -n "$list" ]] || return 0

  printf "\033[0;34m==>\033[0m $(tput bold)%s$(tput sgr0)\n" "$title"
  while IFS= read -r line; do
    if [[ "$line" =~ '^(.+) \((.+)\) != (.+)$' ]]; then
      name="${match[1]}" from="${match[2]}" to="${match[3]}"
      clean_from=$(_brew_display_version "$from")
      clean_to=$(_brew_display_version "$to")
      # Only the dropped part changed (e.g. a new build): show the full versions
      [[ "$clean_from" == "$clean_to" ]] && clean_from="$from" clean_to="$to"
      line="$name ($clean_from) != $clean_to"
    fi
    print -r -- "$line"
  done <<< "$list"
}

# Automatic brew update and upgrade with detailed summary
# Shows separate lists of outdated formulae and casks before the upgrade, and of
# updated ones after completion
brewuy() {
  local line skipping=0 found=0
  local -a rest color_env
  # brew drops its colors when piped, so ask for them if we are on a terminal
  [[ -t 1 ]] && color_env=(HOMEBREW_COLOR=1)

  # `brew update` lists outdated packages by name only, in columns. Drop those
  # sections and hold back what follows them, to print our own lists in their place.
  env $color_env brew update | while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" == *"==>"*"Outdated "(Formulae|Casks)* ]]; then
      skipping=1 found=1
      continue
    elif [[ -z "$line" || "$line" == *"==>"* ]]; then
      skipping=0
    fi
    (( skipping )) && continue
    if (( found )); then
      rest+=("$line")
    else
      print -r -- "$line"
    fi
  done

  OUTDATED_FORMULAE=$(brew outdated --formula --verbose)
  OUTDATED_CASKS=$(brew outdated --cask --verbose)

  if (( found )); then
    _brew_print_package_list "Outdated Formulae" "$OUTDATED_FORMULAE"
    [[ -n $OUTDATED_FORMULAE && -n $OUTDATED_CASKS ]] && echo ''
    _brew_print_package_list "Outdated Casks" "$OUTDATED_CASKS"
    (( $#rest )) && print -rl -- "${rest[@]}"
  fi

  if [[ -n $OUTDATED_FORMULAE || -n $OUTDATED_CASKS ]]; then
    echo -e "\nGoing to run 'brew upgrade'\n"
    brew upgrade -y
    printf "\n\033[0;34m==>\033[0m $(tput bold)brew update && brew upgrade$(tput sgr0) executed\033[0;32m successfully\033[0m\n"

    if [[ -n $OUTDATED_CASKS ]]; then
      echo ''
      _brew_print_package_list "Updated casks:" "$OUTDATED_CASKS"
    fi
    if [[ -n $OUTDATED_FORMULAE ]]; then
      echo ''
      _brew_print_package_list "Updated formulae:" "$OUTDATED_FORMULAE"
    fi
  else
    printf "\n\033[0;33m==>\033[0m $(tput bold)No outdated packages. Skipping upgrade.$(tput sgr0)\n"
  fi
  echo ''
}

# Convenient aliases for Homebrew operations
alias uu="brewuu"   # Interactive brew update and upgrade with confirmation
alias uy="brewuy"   # Automatic brew update and upgrade with summary
alias bs="brew search"   # Search for Homebrew packages
alias bi="brew info"     # Show information about a Homebrew package
alias bin="brew install" # Install a Homebrew package

