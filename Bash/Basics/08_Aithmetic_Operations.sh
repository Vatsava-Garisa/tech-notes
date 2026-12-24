#!/bin/bash


echo "***** Using let *****"
# By adding let before the variable name we can perform aithmetic operations
x=10
y=20
let sum=${x}+${y}
echo "${x} + ${y} = ${sum}"
echo "${x} - ${y} = $((${x} - ${y}))"
echo "${x} * ${y} = $((${x} * ${y}))"

echo "***** Using (()) *****"
let a++
echo "${a}"
((a++))
echo "$((a++))"
echo "${a}"
