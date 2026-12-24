
/**
 * Arrays with single datatype.
 */
let names = ["John", "Justin", "Alex"];
names.push("Salma");
// names.push(100);

/*****/

let ages: number[] = [20, 26, 38, 30];
ages.push(500);
// ages.push("Alex");

/*****/

/**
 * Arrays with multiple datatype.
 * Order doesn't matter.
 */
let person: (string | number | boolean)[] = ["Batman", 28, "Male", 2050, false];
person.push("Daddario");
person.push(true);
// person.push({ name: "Brian" });
