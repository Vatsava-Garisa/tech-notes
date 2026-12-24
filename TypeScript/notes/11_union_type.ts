
/** Union ( | )
 * Store values of multiple datatypes.
 */

let isMarried: boolean | number;
isMarried = true;
isMarried = 1;

/*****/

function logAge(age: string | number) {
    if (typeof age === "string") {
        age = age.trim();
    }
    console.log(`Your age is ${age}`);
}
logAge(25);
logAge(" 50 ");
