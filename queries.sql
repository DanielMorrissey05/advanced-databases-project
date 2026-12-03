-- Add any queries that you write against the database in this file
-- Add any stored procedures, triggers, or views as needed here

--User related queries
--1. Creating a new user account
DELIMITER //

CREATE PROCEDURE create_account(
    IN p_full_name VARCHAR(150),
    IN p_email VARCHAR(255),
    IN p_password VARCHAR(255),
    IN p_bio VARCHAR(255)
)
BEGIN
    INSERT INTO user (full_name, email, password, bio, join_date, last_login)
    VALUES (p_full_name, p_email, p_password, p_bio, CURRENT_DATE, CURRENT_DATE);
END //
DELIMITER ;

--2. Automatically create a wallet for a new user
DELIMITER //

CREATE TRIGGER create_user_wallet
AFTER INSERT ON user
FOR EACH ROW
BEGIN
    INSERT INTO wallet (user_id, balance, updated_at)
    VALUES (NEW.id, 0.00, CURRENT_DATE);
END //
DELIMITER ;

--3. Registering a new user account
CALL create_account('Daniel Murphy', 'daniel.murphy@example.com', 'DemoPass501!', 'I enjoy playing FPS and puzzle games.');

--4. Retrieve the new users account and wallet
SELECT u.id, u.full_name, u.email, u.join_date, w.balance
FROM user u
INNER JOIN wallet w ON u.id = w.user_id
WHERE u.email = 'daniel.murphy@example.com';

--5. Adding funds to a users wallet
DELIMITER //

CREATE PROCEDURE add_wallet_funds(
    IN p_user_id BIGINT UNSIGNED,
    IN p_amount DECIMAL(10,2)
)
BEGIN
    IF p_amount IS NULL OR p_amount <=0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Amount must be positive';
    END IF;


    UPDATE wallet
    SET balance = balance + p_amount,
        updated_at = CURRENT_DATE
    WHERE user_id = p_user_id;


    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Wallet not found';
    END IF;
END //
DELIMITER ;

--6. Adding funds amount to the wallet
CALL add_wallet_funds(501, 50.00);

--7. Creating a user profile view
CREATE VIEW user_profile AS
SELECT u.id, u.full_name, u.bio, u.join_date, u.last_login,

(SELECT COUNT(*)
    FROM library l
    WHERE l.user_id = u.id) AS total_games,

(SELECT COUNT(CASE
        WHEN fr.sender_id = u.id THEN fr.receiver_id
        ELSE fr.sender_id
    END)
FROM friend_request fr
WHERE (fr.sender_id = u.id OR fr.receiver_id = u.id)
AND fr.status = 'Accepted') AS total_friends
FROM user u;

--8. Retrieving a user profile
SELECT *
FROM user_profile
WHERE id = 2;

--Store related queries
--1. Purchasing a game with a wallet balance
DELIMITER //

CREATE PROCEDURE purchase_game(
    IN p_user_id BIGINT UNSIGNED,
    IN p_game_id BIGINT UNSIGNED
)
BEGIN
    DECLARE p_price DECIMAL(10,2);
    DECLARE p_balance DECIMAL(10,2);

    START TRANSACTION;

    SELECT balance INTO p_balance FROM wallet WHERE user_id = p_user_id FOR UPDATE;
    SELECT price INTO p_price FROM game WHERE id = p_game_id;

    IF p_price IS NULL OR p_price < 0 THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Game not found or invalid price';
    END IF;

    IF p_balance IS NULL THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Wallet not found';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM library
        WHERE user_id = p_user_id
        AND game_id = p_game_id
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User already owns this game';
    END IF;

    IF p_balance < p_price THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Insufficiant wallet funds';
    END IF;

    UPDATE wallet SET balance = balance - p_price, updated_at = CURRENT_DATE
    WHERE user_id = p_user_id;

    INSERT INTO library (user_id, game_id, price_paid, purchased_at)
    VALUES (p_user_id, p_game_id, p_price, CURRENT_DATE);
    COMMIT;
END //
DELIMITER ;

--2. Automatically removes purchased games from the wishlist
DELIMITER //

CREATE TRIGGER remove_purchased_wishlist_game
AFTER INSERT ON library
FOR EACH ROW
BEGIN
    DELETE FROM wishlist
    WHERE user_id = NEW.user_id
    AND game_id = NEW.game_id;
END //
DELIMITER ;

--3. Purchasing a selected game
CALL purchase_game(16, 620);

--4. Retrieving the updated balance
SELECT u.id, u.full_name, w.balance, w.updated_at
FROM user u
INNER JOIN wallet w ON u.id = w.user_id
WHERE u.id = 16;

--5. Creating a purchase history view
CREATE VIEW purchase_history AS
SELECT
    l.id AS purchase_id,
    l.user_id,
    g.id AS game_id,
    g.title,
    l.price_paid,
    l.purchased_at
FROM library l
INNER JOIN game g ON l.game_id = g.id;

--6. Retrieving a users purchase history
SELECT *
FROM purchase_history
WHERE user_id = 501
ORDER BY purchased_at DESC, purchase_id DESC;