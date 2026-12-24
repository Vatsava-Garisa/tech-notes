#!/bin/bash

# ******************** if-else ********************
read -p "Enter your marks: " marks

: "cmd2 runs only if cmd1 succeeds (exit status 0)."
(( ${marks} > 40 )) && echo "Congrats..." || echo "You can die 💀"

echo -e "\nOlder Version"
# >, <, >=, <=, ==, !=
if (( ${marks} >= 40 )); then
    echo "Congrats..."
else
    echo "You can die 💀"
fi

echo -e "\nNewer Version"
# -gt, -lt, -ge, -le, -eq, -ne
if [ "$marks" -ge 40 ]; then
    echo "Congrats..."
else
    echo "You can die 💀"
fi


# ******************** elif ********************
read -p "Enter a positive number: " num

if (( ${num} < 0 )); then
    echo "${num} is not a positive number"
elif (( ${num} % 2 == 0 )); then
    echo "${num} is Even"
else
    echo "${num} is Odd"
fi

