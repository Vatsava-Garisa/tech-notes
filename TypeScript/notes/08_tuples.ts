
/**
 * TypeScript tuple is a fixed length, ordered collection of elements where each element has a specific type.
 * - **Fixed length**: Unlike regular array, tuples have a predetermined number of elements that cannot be changed after creation.
 * - **Ordered**: The order of the elements is significant, as each elements type corresponds to a specific position with the tuple.
 * - **Typed**: Each element canhave a different type, providing strict type control for enhanced maintainability & predictibality.
 */

let person: [string, number, boolean] = ["John", 20, true];

/**
 * We can push elements without any errors.
 */
person.push("Elton");
person.push("Daddario");

/**
 * We cannot assign an array with differnt types and length
 */
person = ["Daddario", 26, true];
// person = ["Daddario"];
