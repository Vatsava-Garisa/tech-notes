
/**
 * **strict**: Enable strict type checking.
 * - It automatically enables a list of type checking options.
 * - If we don't want some options to be enables we can disable the "strict" and manually enable the options we need.
 * 
 * **noImplicitAny**: Do not allow any parameter to have "any" implicitly.
 * 
 * **strictNullChecks**: Checks for a possible "null" values and throw an error
 * 
 * **strictBindCallApply**: Chekc that the arguments for "bind", "call", and "apply" methods match the original function.
 * 
 * **alwaysStrict**: Makes sure that the emitted files are generated in strict mode.
 */

let tsconfig = {
    "strict": true,
    "noImplicitAny": true,
    "strictNullChecks": true,
    "strictBindCallApply": true,
    "alwaysStrict": true
};
