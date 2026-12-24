
/**
 * Custom types for reusability.
 */

type UserTypes = "ADMIN" | "USER" | "MANAGER";

type User = {
    name: string;
    email: string;
    password: string;
    age: number;
    user_type: UserTypes;
    profile_pic?: string;
};

let newUser: User = {
    name: "Batman",
    email: "bat@gotham.com",
    password: "IamBatman",
    age: 26,
    user_type: "ADMIN"
};
