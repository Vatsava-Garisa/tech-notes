
/**
 * Function type for callbacks.
 */

function sumNumbers(num1: number, num2: number, customPrint: (message: string, result: number) => void) {
    const result = num1 + num2;
    customPrint(`Your total is: `, result);
}

function displayMessage(message: string, result: number) {
    console.log(message + result);
}

sumNumbers(10, 20, displayMessage);
