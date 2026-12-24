
/**
 * **rootDir**: Tell TSC which folder option it should look for TypeScript files for compilation.
 * - By default it is set to root directory.
 * - TSC will also compile other TypeScript files if "include: ["./src"]" is not specified.
 * 
 * **outDir**: Tell TSC in which folder it should generate the output JavaScript files.
 * - By default generates output file in the same folder where TypeScript file is.
 */

let tsconfig = {
    "rootDir": "./src",
    "outDir": "./dist"
};
