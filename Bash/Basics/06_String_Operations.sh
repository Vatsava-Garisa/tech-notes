#!/bin/bash

myString="Mumen Rider is the BRAVEST superhero"

# Length of a String
length=${#myString}
echo "${myString}: is ${length} characters long"

# Uppercase
upper=${myString^^}
echo "${upper}"

# Lowercase
lower=${myString,,}
echo "${lower}"

# Replace
modified=${myString/"BRAVEST"/"KINDEST"}
echo "${modified}"

# Slicing
echo "${myString:0:11}"
echo "${myString:0}"
