
/**
 * Enums start with 0 by default.
 */

enum Roles {
    SUPER_ADMIN,
    ADMIN,
    USER,
    SECURITY
};

const user: { name: string; email: string; role: Roles } = {
    name: "Daddario",
    email: "alex@hotmail.com",
    role: Roles.ADMIN
};

console.log(Roles);
console.log(user);

/*****/

/**
 * We can manually alter the order with auto-incerment or initialize our own value.
 */
enum Access_Modifiers {
    READ_ONLY = 10,
    WRITE_ONLY,
    READ_WRITE,
}

console.log(Access_Modifiers);
