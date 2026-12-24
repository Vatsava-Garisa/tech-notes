
# Common Numeric Data Types in SQL

* **Type**: `smallint (2 bytes)`
**Example**: 32767
**Description / Use Case**: Used for small integers, such as age or quantity within a limited range.

* **Type**: `integer / int (4 bytes)`
**Example**: 2025
**Description / Use Case**: The most common choice for general-purpose integer values.

* **Type**: `bigint (8 bytes)`
**Example**: 9876543210
**Description / Use Case**: Suitable for very large integers, like population counts or financial transactions on a massive scale.

* **Type**: `decimal(p, s) / numeric(p, s)`
**Example**: 12345.67
**Description / Use Case**: Ideal for exact numbers where precision is critical, such as currency.

* **Type**: `real (4 bytes)`
**Example**: 3.14
**Description / Use Case**: A floating-point number for approximate values.

* **Type**: `double precision (8 bytes)`
**Example**: 3.14159265358979
**Description / Use Case**: Offers a higher degree of precision for floating-point numbers.

* **Type**: `serial / bigserial`
**Example**: Auto-incrementing
**Description / Use Case**: A convenient way to generate unique identifiers for primary keys, as it automatically increments.

💡 Tip: Use numeric for money to avoid floating-point rounding errors.


``` 
CREATE TABLE employee (
    id SERIAL, 
    age SMALLINT, 
    salary DECIMAL(10, 2), 
    loan BIGINT
);
```
