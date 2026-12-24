#!/bin/bash

echo "Choose an option"
echo "a = To see the current date"
echo "b = List all the files in the current directory"
echo "c = To print current working directory"
read choice

case "${choice}" in
    a) 
        date 
        hostname
        ;;
    b) 
        ls -lah 
        ;;
    c) 
        pwd 
        ;;
    *) 
        echo "Invalid option: ${choice}" 
        ;;
esac



