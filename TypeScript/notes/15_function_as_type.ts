
/**
 * Type of a function with arguments types and return types.
 */

type Calculate = (a: number, b: number) => number;

const sumNumbers: Calculate = (num1, num2) => {
    return num1 + num2;
}

const subtractNumbers: Calculate = (num1, num2) => {
    return num1 - num2;
}

/*****/

type Greet = (name: string) => void;
type User = {
    name: string;
    age: number;
    greet: Greet;
}

const greetUser = (name: string) => console.log(`Hi ${name}, I am Batman`);

let newUser: User = {
    name: "Batman",
    age: 28,
    greet: greetUser
}

