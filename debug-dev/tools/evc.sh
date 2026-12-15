#!/bin/bash
# compact event view: logic lines + first dialogue line after each MSG
bash "$(dirname "$0")/ev.sh" "$1" "$2" 100000 | awk '/^ *MSG/{m=1; next} /^ *"/{ if(m){print substr($0,1,150); m=0}; next} {m=0; print substr($0,1,190)}' | head -${3:-150}
