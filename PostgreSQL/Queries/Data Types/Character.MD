
# Common Character Data Types in SQL

* **Type**: `char(n)`
**Example**: 'USA'
**Description / Use Case**: Fixed-length text; pads with spaces if shorter.

* **Type**: `varchar(n)`
**Example**: 'PostgreSQL'
**Description / Use Case**: Variable length with a limit; good for names, codes.


* **Type**: `text`
**Example**: 'This is a long text...'
**Description / Use Case**: Unlimited length text; best when you don’t need a length check.


💡 Tip: In modern PostgreSQL, text and varchar have the same performance.
