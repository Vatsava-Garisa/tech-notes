/* All user related information will be in 'mysql.user' table */
SELECT *
FROM mysql.user;
/* Create Users */
CREATE USER 'username' @'host' IDENTIFIED BY 'password';
/* Eg */
CREATE USER 'sree' @'127.0.0.1' IDENTIFIED BY '123456';
/* Can access from localhost only */
CREATE USER 'sree' @'%' IDENTIFIED BY '123456';
/* Can access from any host */
CREATE USER 'sree' @'%.assettl.com' IDENTIFIED BY '123456';
/* Can access from any subdomain of '.assettl.com' */
/* Show the permissions/grants for the given user */
SHOW GRANTS FOR 'sree' @'%';
/* Update Password for Users */
ALTER USER 'username' @'host' IDENTIFIED BY 'newpassword';
SET PASSWORD FOR 'username' @'host' = '123456';
UPDATE mysql.user
SET authentication_string = PASSWORD('newpassword')
WHERE User = 'username'
    AND Host = 'host';
FLUSH PRIVILEGES;
/* Delete Users */
/* NOTE: When the user has already started the session and that user is dropped, they can still perform operations.
 Once theconnection is lost, they can't connect again
 */
DROP USER 'username' @'host';
/* Eg */
DROP USER 'sree' @'%';
/* Single user delete */
DROP USER 'sree1' @'%',
DROP USER 'sree2' @'$';
/* Multi[ple] user delete */
SELECT USER();
SELECT SESSION_USER();
SELECT SYSTEM_USER();
SELECT CURRENT_USER();