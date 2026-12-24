
/**
 * Return type of the function.
 */

function sum(num1: number, num2: number): number {
    return num1 + num2;
}

let total: number;
total = sum(10, 19);

/*****/

/**
 * If a function is not returning any value we should always use "void", not the "undefined".
 */
function greet(name: string): void {
    console.log(`Welcome ${name}...`);
}

let myName = "Batman";
greet(myName);
