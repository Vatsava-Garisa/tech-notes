
/** any
 * Store values of any datatype.
 * Before assigning any value, the type of the variable will be "undefined".
 */
let mixedData;

console.log(typeof mixedData);

mixedData = "Alex";
mixedData = true;
mixedData = 100000;

console.log(typeof mixedData);

/*****/

let arr: any[] = [];
arr.push("Tom");
arr.push(false);
arr.push(90);
