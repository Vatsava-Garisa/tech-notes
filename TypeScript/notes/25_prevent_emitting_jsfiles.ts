
/**
 * **noEmit**: Disable emitting the JavaScript files after the compilation.
 * - To check the TypeScript files if there are any compilation errors. For this we do not need to genenrate the JS files.
 * 
 * **noEmitOnError**: Disable emitting files if any type checking errors are reported.
 * 
 * **removeComments**: Remove comments in the compiled JS files.
 */

let tsconfig = {
    "noEmit": false,
    "noEmitOnError": true,
    "removeComments": true
};
