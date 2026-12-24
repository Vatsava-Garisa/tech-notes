#!/bin/bash

# There should be no spaces between the Vaiable name, = and the value.
name="Sree Vatsava"
readonly age=24
echo "My name is ${name}"
echo "I am ${age} years old"
name="Mumen Rider"
echo "My inspiration is ${name}"
age=28
echo "${name} is ${age} years old"

read -p "Enter your age: " myVar && readonly myVar
