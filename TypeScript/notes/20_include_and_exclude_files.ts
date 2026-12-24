
/**
 * **include**: List of files or directories that typescript compiler should include for compilation.
 * 
 * **exclude**: List of files or directories that typescript compiler should exclude for compilation.
 * - If not added explicitly, "node_modules" is implicitly included in "exclude" array.
 * - If added explicitly, we have to mention "node_modules" otherwise tsc will check the files in node_modules also.
 * 
 * **files**: List of files that typescript compiler should include for compilation.
 * - If we only have files or in smaller projects we can make use of the "files" option.
 */

let tsconfig = {
    "include": ["src", "server.ts"],
    "exclude": ["node_modules", "**/*.dev.ts"],
    "files": ["app.ts", "server.ts"]
};
