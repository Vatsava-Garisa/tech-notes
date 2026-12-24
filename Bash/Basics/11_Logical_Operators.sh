# !/bin/bash

echo "Check your eligibility for work"

read -p "Enter your age: " age

if (( ${age} <= 0 )); then
    echo "Invalid age: ${age}"
elif (( (${age} >= 18) && (${age} <= 60) )); then
    echo "Eligible"
else 
    echo "Not Eligible"
fi


echo "Check VOWELS"

# Approach-1
read -p "Enter a character: " char
lowercase_vowels="aeiou"
uppercase_vowels="AEIOU"

if ((${#char} > 1)); then
    echo "${char} is not a character, please provide a single character"
elif [[ ${lowercase_vowels} == *"${char}"* ]] || [[ ${uppercase_vowels} == *"${char}"* ]]; then
    echo "${char} is a vowel"
else
    echo "${char} is not a vowel"
fi


# Approach-2
# Get ASCII code of the character
ascii=$(printf "%d" "'${char}")

# ASCII codes for vowels:
# a=97, e=101, i=105, o=111, u=117
# A=65, E=69, I=73, O=79, U=85

if (( ascii == 97 || ascii == 101 || ascii == 105 || ascii == 111 || ascii == 117 ||
      ascii == 65 || ascii == 69 || ascii == 73 || ascii == 79 || ascii == 85 )); then
    echo "$char is a vowel"
else
    echo "$char is not a vowel"
fi
