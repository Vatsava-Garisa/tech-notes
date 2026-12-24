#!/bin/bash

for num in 10 20 30 40 50; do
    echo "Number is ${num}"
done

echo -e "\n"
for num in {1..10}; do
    echo "Number is ${num}"
done

echo -e "\n"
for char in "Alexa Bixby ChatGPT"; do
    echo "${char}"
done

echo -e "\n"
for char in Alexa Bixby ChatGPT; do
    echo "${char}"
done

echo -e "\n"
for item in *.sh; do
    echo "File Name: ${item}"
done

echo -e "\n"
for item in $(seq 1 5); do
    echo "Sequence: $item"
done

echo -e "\nBest Usage"
for (( i=1; i<=10; i++ )); do
    echo "Generic For: $i"
done

