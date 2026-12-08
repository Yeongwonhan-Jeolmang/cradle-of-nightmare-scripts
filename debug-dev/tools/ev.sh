#!/bin/bash
# tools/ev.sh MAP EID [maxlines]  -> print all pages of one event from out/events.txt (run tools/dumpall.rb first)
awk -v h="=== M$1[" -v e=" E$2 " 'index($0,"=== ")==1{on=(index($0,h)==1 && index($0,e)>0)} on' "$(dirname "$0")/../out/events.txt" | head -${3:-200}
