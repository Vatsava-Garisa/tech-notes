#!/bin/bash

# ******************** while ********************
echo -e "\nUsing while"
num=1
while ((num < 10)); do
    ((num++))
done
echo $num

# ******************** until ********************
echo -e "\nUsing until"
counter=10
until ((counter == 0)); do
    echo "$((counter--))"
done

