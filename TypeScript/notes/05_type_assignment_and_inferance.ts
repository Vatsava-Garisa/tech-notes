
/** Type Inference
 * When we assign a value to a variable, the datattype of that variable is automatically inferred and set.
 * The datatype canot be changed later in the program.
 */

/**
 * Wrong Approach
 */
function sumOfTwo(num1: any, num2: any) {
    return num1 + num2;
}
console.log(sumOfTwo(10, 10));
console.log(sumOfTwo(10, "10"));

/**
 * Right Approach
 */
function sum(num1: number, num2: number) {
    return num1 + num2;
}
console.log(sum(10, 10));
// console.log(sum(10, "10"));
