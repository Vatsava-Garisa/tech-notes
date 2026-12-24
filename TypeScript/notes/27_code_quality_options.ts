
/** 
 * **noUnusedLocals**: Does not allow to create unused *local* variables.
 * 
 * **noUnusedParameters**: Does not allow to create unused *parameters* in functions.
 * 
 * **noImplicitReturns**: When enabled, TypeScript will check all code paths in a function to ensure they return a value.
 * 
 * **allowUnreachableCode**: Throws error if there is any unreachable code.
 * - This does not affect errors on the basis of code which appears to be unreachable due to type analysis.
 * 
 * **exactOptionalPropertyTypes**: TypeScript applies stricter rules around how it handles properties on type or interfaces which have a ? prefix.
 * 
 * **noImplicitAny**: TypeScript will issue an error whenever it would have inferred any.
 */

let tsconfig = {
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "noImplicitReturns": true,
    "allowUnreachableCode": false,
    "exactOptionalPropertyTypes": true,
    "noImplicitAny": true,
};
