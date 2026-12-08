-- Add any queries that you write against the database in this file
-- Add any stored procedures, triggers, or views as needed here

--User related queries
--1. This procedure creates a new user account
DELIMITER //

CREATE PROCEDURE create_account(
    IN p_full_name VARCHAR(150),
    IN p_email VARCHAR(255),
    IN p_password VARCHAR(255),
    IN p_bio VARCHAR(255)
)
BEGIN
    IF p_password IS NULL OR CHAR_LENGTH(p_password) < 8 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Password must be at least 8 characters';
    END IF;
    
    IF EXISTS (
        SELECT 1
        FROM user
        WHERE email = p_email
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email is already registered';
    END IF;

    INSERT INTO user (full_name, email, password, bio, join_date, last_login)
    VALUES (p_full_name, p_email, p_password, p_bio, CURRENT_DATE, CURRENT_DATE);
END //
DELIMITER ;

--2. This trigger creates a wallet for a new user
DELIMITER //

CREATE TRIGGER create_user_wallet
AFTER INSERT ON user
FOR EACH ROW
BEGIN
    INSERT INTO wallet (user_id, balance, updated_at)
    VALUES (NEW.id, 0.00, CURRENT_DATE);
END //
DELIMITER ;

CALL create_account('Daniel Murphy', 'daniel.murphy@example.com', 'DemoPass16!', 'I enjoy playing FPS and puzzle games.');

--3. Retrieve the new users account and wallet the email is a parameter to treat it as data
DELIMITER //

CREATE PROCEDURE get_account_and_wallet(
    IN p_email VARCHAR(255)
)
BEGIN
    SELECT u.id, u.full_name, u.email, u.join_date, w.balance
    FROM user u
    INNER JOIN wallet w ON u.id = w.user_id
    WHERE u.email = p_email;
END //
DELIMITER ;

CALL get_account_and_wallet('daniel.murphy@example.com');

--4. Add funds to a users wallet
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

CALL add_wallet_funds(16, 50.00);

--5. This is a user profile view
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

--6. Retrieving a user profile
DELIMITER //

CREATE PROCEDURE get_user_profile(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT *
    FROM user_profile
    WHERE id = p_user_id;
END //
DELIMITER ;

CALL get_user_profile(16);

--Store related queries
--1. This procedure purchases a game with a wallet balance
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

--2. This trigger automatically removes purchased games from the wishlist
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

CALL purchase_game(16, 620);

--3. this retrieves the users updated balance
DELIMITER //

CREATE PROCEDURE get_user_wallet(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT balance, updated_at
    FROM wallet
    WHERE user_id = p_user_id;
END //
DELIMITER ;

CALL get_user_wallet(16);

--4. This is a purchase history view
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

--5. This retrieves a users purchase history
DELIMITER //

CREATE PROCEDURE get_purchase_history(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT *
    FROM purchase_history
    WHERE user_id = p_user_id
    ORDER BY purchased_at DESC, purchase_id DESC;
END //
DELIMITER ;

CALL get_purchase_history(16);

--Library and wishlist related queries
--1. User starts playing a game with this procedure
DELIMITER //

CREATE PROCEDURE start_playing(
    IN p_user_id BIGINT UNSIGNED,
    IN p_game_id BIGINT UNSIGNED
)
BEGIN
    DECLARE p_library BIGINT UNSIGNED;

    START TRANSACTION;

    SELECT id INTO p_library FROM library WHERE user_id = p_user_id AND game_id = p_game_id FOR UPDATE;

    IF p_library IS NULL THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User does not own this game';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM play_session
        WHERE user_id = p_user_id
        AND game_id = p_game_id
        AND end_time IS NULL
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Game is currently being played';
    END IF;

    INSERT INTO play_session (user_id, game_id, start_time, end_time)
    VALUES (p_user_id, p_game_id, NOW(), NULL);
    COMMIT;
END //
DELIMITER ;

CALL start_playing(16, 620);

--3. User stops playing a game
DELIMITER //
CREATE PROCEDURE stop_playing(
    IN p_user_id BIGINT UNSIGNED,
    IN p_game_id BIGINT UNSIGNED
)
BEGIN
    DECLARE p_library BIGINT UNSIGNED;

    START TRANSACTION;

    SELECT id INTO p_library FROM library WHERE user_id = p_user_id AND game_id = p_game_id FOR UPDATE;

    IF NOT EXISTS (
        SELECT 1
        FROM play_session
        WHERE user_id = p_user_id
        AND game_id = p_game_id
        AND end_time IS NULL
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Game is not currently being played';
    END IF;

    UPDATE play_session
    SET end_time = NOW()    
    WHERE user_id = p_user_id
    AND game_id = p_game_id
    AND end_time IS NULL;
    COMMIT;
END //
DELIMITER ;

CALL stop_playing(16, 620);

--4. This lists a users owned games with their total playtime
DELIMITER //
CREATE PROCEDURE get_owned_games_playtime(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT
        g.id,
        g.title,
        ROUND(IFNULL(SUM(TIMESTAMPDIFF(SECOND,
            ps.start_time,
        ps.end_time
    )), 0)) / 3600, 2 AS total_hours
FROM library l
INNER JOIN game g ON l.game_id = g.id
LEFT JOIN play_session ps ON l.user_id = ps.user_id
    AND l.game_id = ps.game_id
WHERE l.user_id = p_user_id
GROUP BY g.id, g.title
ORDER BY total_hours DESC;
END //
DELIMITER ;

CALL get_owned_games_playtime(16);

--5. This retrieves when each owned game was last played
DELIMITER //

CREATE PROCEDURE get_owned_games_last_played(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT
        g.id,
        g.title,
        MAX(CASE WHEN ps.end_time IS NOT NULL THEN ps.end_time ELSE ps.start_time END) AS last_played
FROM library l
INNER JOIN game g ON l.game_id = g.id
LEFT JOIN play_session ps ON l.user_id = ps.user_id
    AND l.game_id = ps.game_id
WHERE l.user_id = p_user_id
GROUP BY g.id, g.title
ORDER BY last_played DESC;
END //
DELIMITER ;

CALL get_owned_games_last_played(16);

--6. Add a game to a users wishlist
DELIMITER //

CREATE PROCEDURE add_to_wishlist(
    IN p_user_id BIGINT UNSIGNED,
    IN p_game_id BIGINT UNSIGNED
)
BEGIN
    DECLARE p_position INT;
    DECLARE p_user BIGINT UNSIGNED;

    START TRANSACTION;

    SELECT id INTO p_user FROM user WHERE id = p_user_id FOR UPDATE;

    IF p_user IS NULL THEN
	ROLLBACK;
	SIGNAL SQLSTATE '45000'
	SET MESSAGE_TEXT = 'User not found';
    END IF;

    IF NOT EXISTS ( 
        SELECT 1 
        FROM game
        WHERE id = p_game_id
    ) THEN 
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Game not found';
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

        IF EXISTS ( 
        SELECT 1 
        FROM wishlist
        WHERE user_id = p_user_id
        AND game_id = p_game_id
    ) THEN 
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Game is already in wishlist';
        END IF;

    SELECT COALESCE(MAX(position), 0) + 1 INTO p_position
    FROM wishlist
    WHERE user_id = p_user_id;

    INSERT INTO wishlist (user_id, game_id, position, added_at)
    VALUES (p_user_id, p_game_id, p_position, CURRENT_DATE);

    COMMIT;
END //
DELIMITER ;

CALL add_to_wishlist(16, 400);

--7. This retrieves a users ordered wishlist with game details
DELIMITER //

CREATE PROCEDURE get_user_wishlist(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT w.position, g.id, g.title, g.price, g.description, g.release_date, w.added_at
    FROM wishlist w
    INNER JOIN game g ON w.game_id = g.id
    WHERE w.user_id = p_user_id
    ORDER BY w.position ASC;
END //

CALL get_user_wishlist(16);

--Review and tag related queries
--1. This PROCEDURE validates game ownership before reviewing the game and ensures a user can only review a game once
DELIMITER //

CREATE PROCEDURE review_a_game(
    IN p_user_id BIGINT UNSIGNED,
    IN p_game_id BIGINT UNSIGNED,
    IN p_rating TINYINT UNSIGNED,
    IN p_recommended ENUM('Yes', 'Neutral', 'No'),
    In p_review_text TEXT
    )
    BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM library
        WHERE user_id = p_user_id
        AND game_id = p_game_id
    ) THEN 
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User does not own this game';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM review
        WHERE user_id = p_user_id
        AND game_id = p_game_id
    ) THEN 
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User already reviewed this game';
        END IF;

    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Rating must be between 1 and 5';
    END IF;
        
    INSERT INTO review(user_id, game_id, recommended, rating, review_text, created_at, updated_at)
    VALUES(p_user_id, p_game_id, p_recommended, p_rating, p_review_text, CURRENT_DATE, CURRENT_DATE);
END //
DELIMITER ;

CALL review_a_game(16, 620, 'Yes', 'Great visuals and combat');

--3. Voting a review helpful or unhelpful
DELIMITER //

CREATE PROCEDURE vote_review(
    IN p_user_id BIGINT UNSIGNED,
    IN p_review_id BIGINT UNSIGNED,
    IN p_helpful ENUM('Yes', 'No')
)
BEGIN 
    IF EXISTS (
        SELECT 1
        FROM review_vote
        WHERE user_id = p_user_id
        AND review_id = p_review_id
    ) THEN 
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User already voted on this review';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM review
        WHERE id = p_review_id
        AND user_id = p_user_id
    ) THEN 
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User cannot vote their own review';
    END IF;

    INSERT INTO review_vote(user_id, review_id, helpful, voted_at)
    VALUES(p_user_id, p_review_id, p_helpful, CURRENT_DATE);
END //
DELIMITER ;

CALL vote_review(16, 1, 'Yes');

--4. This view displays a games review details
CREATE VIEW game_review_details AS
SELECT
    r.id AS review_id,
    r.user_id,
    u.full_name,
    g.id AS game_id,
    g.title,
    r.recommended,
    r.rating,
    r.review_text,
    r.created_at,
    r.updated_at,
    COUNT(CASE WHEN rv.helpful = 'Yes' THEN 1 END) AS helpful_votes,
    COUNT(CASE WHEN rv.helpful = 'No' THEN 1 END) AS unhelpful_votes
FROM review r
INNER JOIN game g ON r.game_id = g.id
INNER JOIN user u ON r.user_id = u.id
LEFT JOIN review_vote rv ON r.id = rv.review_id
GROUP BY r.id, r.user_id, u.full_name, g.id, g.title, r.recommended, r.rating, r.review_text, r.created_at, r.updated_at;

--5. This lists a games reviews
DELIMITER //

CREATE PROCEDURE get_game_reviews(
    IN p_game_id BIGINT UNSIGNED
)
BEGIN
    SELECT *
    FROM game_review_details
    WHERE game_id = p_game_id
    ORDER BY created_at DESC;
END //
DELIMITER ;

CALL get_game_reviews(620);

--6. A user applies a tag to a game with this procedure
DELIMITER //

CREATE PROCEDURE apply_tag_to_game(
    IN p_user_id BIGINT UNSIGNED,
    IN p_game_id BIGINT UNSIGNED,
    IN p_tag_id BIGINT UNSIGNED
)
BEGIN
    DECLARE p_game BIGINT UNSIGNED;

    START TRANSACTION;

    SELECT id INTO p_game FROM game WHERE id = p_game_id FOR UPDATE;

    IF p_game IS NULL THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Game not found';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM user
        WHERE id = p_user_id
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User not found';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM tag
        WHERE id = p_tag_id
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Tag not found';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM user_game_tag
        WHERE user_id = p_user_id
        AND game_id = p_game_id
        AND tag_id = p_tag_id
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'User already applied this tag';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM game_tag
        WHERE game_id = p_game_id
        AND tag_id = p_tag_id
    ) THEN
        INSERT INTO game_tag (game_id, tag_id, votes)
        VALUES (p_game_id, p_tag_id, 0);
    END IF;

    INSERT INTO user_game_tag (user_id, game_id, tag_id, applied_at)
    VALUES (p_user_id, p_game_id, p_tag_id, CURRENT_DATE);

    COMMIT;
END //
DELIMITER ;

CALL apply_tag_to_game(16, 620, 10);

--Social Feature related queries
--1. This procedure sends a friend request and prevents duplicate requests on both sides
DELIMITER //

CREATE PROCEDURE send_a_friend_request(
        IN p_sender_id BIGINT UNSIGNED,
        IN p_receiver_id BIGINT UNSIGNED
    )
    BEGIN

    IF EXISTS (
        SELECT 1
        FROM friend_request
        WHERE (sender_id = p_sender_id AND receiver_id = p_receiver_id)
        OR (sender_id = p_receiver_id AND receiver_id = p_sender_id)
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'A friend request already exists between these users';
    END IF;

    INSERT INTO friend_request (sender_id, receiver_id, status, requested_at)
    VALUES (p_sender_id, p_receiver_id, 'Pending', CURRENT_DATE);
   END //
DELIMITER ;

CALL send_a_friend_request(16, 2);

--3. This lists a users incoming pending friend requests
DELIMITER //

CREATE PROCEDURE get_incoming_friend_requests(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT *
    FROM friend_request
    WHERE receiver_id = p_user_id
    AND status = 'Pending';
END //
DELIMITER ;

CALL get_incoming_friend_requests(2);

--4. User accepts a pending friend request
UPDATE friend_request
SET status = 'Accepted'
WHERE sender_id = 16
AND receiver_id = 2
AND status = 'Pending';

--5. User declines a pending friend request
UPDATE friend_request
SET status = 'Declined'
WHERE sender_id = 3
AND receiver_id = 2
AND status = 'Pending';

--6. This view displays mutual friends
CREATE VIEW user_friends AS
SELECT
    fr.sender_id AS user_id,
    fr.receiver_id AS friend_id,
    u.full_name AS friend_name
FROM friend_request fr
INNER JOIN user u ON fr.receiver_id = u.id
WHERE fr.status = 'Accepted'

UNION

SELECT
    fr.receiver_id AS user_id,
    fr.sender_id AS friend_id,
    u.full_name AS friend_name
FROM friend_request fr
INNER JOIN user u ON fr.sender_id = u.id
WHERE fr.status = 'Accepted';

--7. This lists a users friends
DELIMITER //

CREATE PROCEDURE get_user_friends(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    SELECT *
    FROM user_friends
    WHERE user_id = p_user_id
    ORDER BY friend_name ASC;
END //
DELIMITER ;

--Search and browse related queries
--1. This searches for games by title using case insensitive matches
SELECT
    id AS game_id,
    title,
    price,
    release_date
FROM game
WHERE LOWER(title) LIKE LOWER('%portal%')
ORDER BY title ASC;

--2. This view displays a games total tag votes
CREATE VIEW total_game_tag_votes AS
SELECT
    gt.game_id,
    gt.tag_id,
    gt.votes AS original_votes,
    COUNT(ugt.id) AS new_votes,
    gt.votes + COUNT(ugt.id) AS total_votes
FROM game_tag gt
LEFT JOIN user_game_tag ugt
    ON gt.game_id = ugt.game_id
    AND gt.tag_id = ugt.tag_id
GROUP BY gt.game_id, gt.tag_id, gt.votes;

--3. This browses 20 games with the most votes for a given tag
SELECT
    gt.game_id,
    g.title,
    g.price,
    t.name AS tag_name,
    gt.total_votes
FROM total_game_tag_votes gt
INNER JOIN game g ON gt.game_id = g.id
INNER JOIN tag t ON gt.tag_id = t.id
WHERE gt.tag_id = 10
ORDER BY gt.total_votes DESC, gt.game_id ASC
LIMIT 20;

--Game statistics related queries
--1. This view displays a games ownership statistics
CREATE VIEW game_owners_stats AS
SELECT
    g.id AS game_id,
    COUNT(l.user_id) AS total_owners
FROM game g
LEFT JOIN library l ON g.id = l.game_id
GROUP BY g.id;

--2. This view displays a games playtime statistics
CREATE VIEW game_playtime_stats AS
SELECT
    g.id AS game_id,
    CASE
        WHEN SUM(TIMESTAMPDIFF(SECOND, ps.start_time, ps.end_time)) IS NULL THEN 0
        ELSE ROUND(SUM(TIMESTAMPDIFF(SECOND, ps.start_time, ps.end_time)) / 3600, 2)
    END AS total_hours
FROM game g
LEFT JOIN play_session ps ON g.id = ps.game_id
GROUP BY g.id;

--3. This view displays a games review statistics
CREATE VIEW game_review_stats AS
SELECT
    g.id AS game_id,
    COUNT(r.id) AS total_reviews,
    ROUND(AVG(r.rating), 2) AS average_rating,
    ROUND(
        COUNT(CASE WHEN r.recommended = 'Yes' THEN 1 END)
        * 100.0 / NULLIF(COUNT(r.id), 0), 2
    ) AS recommended_percentage,
    ROUND(
        COUNT(CASE WHEN r.recommended = 'Neutral' THEN 1 END)
        * 100.0 / NULLIF(COUNT(r.id), 0), 2
    ) AS neutral_percentage,
    ROUND(
        COUNT(CASE WHEN r.recommended = 'No' THEN 1 END)
        * 100.0 / NULLIF(COUNT(r.id), 0), 2
    ) AS not_recommended_percentage
FROM game g
LEFT JOIN review r ON g.id = r.game_id
GROUP BY g.id;

--4. This view combines all the statistics together
CREATE VIEW game_statistics AS
SELECT
    g.id AS game_id,
    g.title,
    gos.total_owners,
    gps.total_hours,
    grs.total_reviews,
    grs.average_rating,
    grs.recommended_percentage,
    grs.neutral_percentage,
    grs.not_recommended_percentage
FROM game g
INNER JOIN game_owners_stats gos ON g.id = gos.game_id
INNER JOIN game_playtime_stats gps ON g.id = gps.game_id
INNER JOIN game_review_stats grs ON g.id = grs.game_id;

--5. This retrieves the statistics for a specific game
SELECT *
FROM game_statistics
WHERE game_id = 620;