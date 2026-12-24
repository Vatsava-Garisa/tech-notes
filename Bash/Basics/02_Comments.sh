#!/bin/bash

# This is a single-line comment
echo "Hello, World!" # This is also a comment

: "
This is a multi-line comment
written using the colon + quotes trick.
The shell ignores everything inside.
"

: << COMMENTS
This is another way to write
multi-line comments in Bash.
Everything between COMMENT markers
will be ignored.
COMMENTS

: << VATSAVA
This is another way to write
multi-line comments in Bash.
Everything between COMMENT markers
will be ignored.
VATSAVA
