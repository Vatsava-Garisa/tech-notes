
/**
 * A variable is like a named storage in which we can store a value.
 * This names storage then can be used over and over again in our code.
 * - Variable name can contain only letters, digits, underscores, and dollar signs.
 * - The first character must not be a digit.
 * - A variable can start with a letter, underscore(_) or dollar sign($).
 * - TypeScript variable names are case sensitive.
 * - TypeScript language's reserved words cannot be used as variable name.
 */

/** 
 * Data type of a variable cannot be changed.
 * Type Inference: When we initialize a variable if we do not explicitly specify a type the TS can automatically infer the 
 * type of the variable.
 */
let num = 100;

const str = "Avengers Assemble";

let myBool;
myBool = false;
myBool = 123;
