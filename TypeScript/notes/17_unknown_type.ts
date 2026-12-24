
/** unknown
 * When we do not know the datatype at the time.
 */

let mixedData1: any;

mixedData1 = "Alex";
mixedData1 = true;
mixedData1 = 100000;

let mixedData2: unknown;

mixedData2 = "Alex";
mixedData2 = true;
mixedData2 = 100000;

/*****/

/**
 * "unknown" type is more restrictive than "any" type.
 * We have to do explicit type checking before assigning. 
 */
let inputVal: unknown;
let myName: string = 'Batman';

inputVal = 100;
// myName = inputVal; // Error as we are not performing explicit type checking

if (typeof inputVal === "string") {
    myName = inputVal;
}
