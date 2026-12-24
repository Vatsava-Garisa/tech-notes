
/** never
 * - When a function is never going to return any value.
 * - "void" and "never" serves different purpose.
 */

function createError(errMsg: string, errCode: number): never {
    throw { code: errCode, message: errMsg };
    console.log("Unreachable code");
}

function greet(name: string): void {
    console.log(`Welcome ${name}...`);
}

console.log(greet("Batman"));
console.log(createError("Not Found", 404));
