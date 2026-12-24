#!/bin/bash

declare -A myArray
myArray=( ["name"]="Sree Vatsava" ["age"]=24 ["city"]="Ronneby" )

: << COMMENT
For better clarity we can also write like
myArray=( 
    ["name"]="Sree Vatsava" 
    ["age"]=24 
    ["city"]="Ronneby" 
)
COMMENT

echo "
Name: ${myArray["name"]} 
Age: ${myArray["age"]}
City: ${myArray["city"]}
"


