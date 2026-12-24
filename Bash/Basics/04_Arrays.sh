#!/bin/bash

# Arrays - Elements separated by spaces
myArray=(1 2 3 4)

: << COMMENT
Values inside an array can be accessed with their indexes.
Array indexes starts with 0.
COMMENT

echo "${myArray[0]}"
echo "${myArray[1]}"

# Output all the elements inside an array with *
echo "Elements of myArray are: ${myArray[*]}"

# Output Range of values
echo "Elements from index 1-3 are: ${myArray[*]:1:3}"

# If the second argument is not provided it outputs the entire elements
echo "Elements from index 2 are: ${myArray[*]:2}"

# Add to an Array
myArray+=(5 6 7 8)
echo "Updated elements are: ${myArray[*]}"

# Update an Array
myArray[2]="Three"
echo "Updated elements are: ${myArray[*]}"

# Remove from an Array
unset myArray[2]
echo "Updated elements are: ${myArray[*]}"
