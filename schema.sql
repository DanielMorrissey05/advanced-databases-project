-- Add your database schema definitions (CREATE TABLE statements) here
-- Add any necessary indexes, constraints, or relationships between tables
-- Add your roles, an example user for each role, and their permissions
--
-- You are NOT required to add the schema for the tables provided to you in the
-- starting database.

--Create Tables
CREATE TABLE user (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    bio VARCHAR(255),
    join_date DATE NOT NULL,
    last_login DATE
    );

CREATE TABLE library (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    game_id BIGINT UNSIGNED NOT NULL,
    price_paid DECIMAL(10,2) NOT NULL,
    purchased_at DATE NOT NULL,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (game_id) REFERENCES game(id),
    UNIQUE (user_id, game_id),
    CHECK (price_paid >= 0)
    );

CREATE TABLE wishlist (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    game_id BIGINT UNSIGNED NOT NULL,
    position INT NOT NULL,
    added_at DATE NOT NULL,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (game_id) REFERENCES game(id),
    UNIQUE (user_id, game_id),
    UNIQUE (user_id, position),
    CHECK (position > 0)
    );

CREATE TABLE play_session (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    game_id BIGINT UNSIGNED NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (game_id) REFERENCES game(id),
    CHECK (end_time IS NULL OR end_time >= start_time)
    );

CREATE TABLE wallet (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    balance DECIMAL(10,2) NOT NULL,
    updated_at DATE,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    UNIQUE (user_id),
    CHECK (balance >= 0)
    );

CREATE TABLE review (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    game_id BIGINT UNSIGNED NOT NULL,
    recommended ENUM('Yes', 'Neutral', 'No') NOT NULL,
    rating TINYINT UNSIGNED NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text VARCHAR(255) NOT NULL,
    created_at DATE NOT NULL,
    updated_at DATE,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (game_id) REFERENCES game(id),
    UNIQUE (user_id, game_id),
    CHECK (updated_at IS NULL OR updated_at >= created_at)
    );


CREATE TABLE review_vote (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    review_id BIGINT UNSIGNED NOT NULL,
    helpful ENUM('Yes', 'No') NOT NULL,
    voted_at DATE NOT NULL,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (review_id) REFERENCES review(id)
        ON DELETE CASCADE,
    UNIQUE (user_id, review_id)
    );

CREATE TABLE review_comment (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    review_id BIGINT UNSIGNED NOT NULL,
    comment_text VARCHAR(255) NOT NULL,
    created_at DATE NOT NULL,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (review_id) REFERENCES review(id)
        ON DELETE CASCADE,
    UNIQUE (user_id, review_id)
    );


CREATE TABLE user_game_tag (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    game_id BIGINT UNSIGNED NOT NULL,
    tag_id BIGINT UNSIGNED NOT NULL,
    applied_at DATE NOT NULL,
    FOREIGN KEY (user_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (game_id, tag_id) REFERENCES game_tag(game_id, tag_id),
    UNIQUE (user_id, game_id, tag_id)
    );


CREATE TABLE friend_request (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    sender_id BIGINT UNSIGNED NOT NULL,
    receiver_id BIGINT UNSIGNED NOT NULL,
    status ENUM('Pending', 'Accepted', 'Declined') NOT NULL,
    requested_at DATE NOT NULL,
    FOREIGN KEY (sender_id) REFERENCES user(id)
        ON DELETE CASCADE,
    FOREIGN KEY (receiver_id) REFERENCES user(id)
        ON DELETE CASCADE,
    UNIQUE (sender_id, receiver_id),
    CHECK (sender_id != receiver_id)
    );

-- Indexes and Explain
--1. This composite index improves loading of incoming pending friend requests and optimises filtering
CREATE INDEX friend_receiver_status
ON friend_request (receiver_id, status);

-- The following Explain
EXPLAIN
SELECT *
FROM friend_request
WHERE receiver_id = 2
AND status = 'Pending';

--2. This composite index finds a specific users purchases more efficiently and improves sorting
CREATE INDEX user_library_date
ON library (user_id, purchased_at);

--The following EXPLAIN
EXPLAIN
SELECT *
FROM purchase_history
WHERE user_id = 501
ORDER BY purchased_at DESC, purchase_id DESC;

--3. This composite index finds a games reviews reccomendation stats directly 
CREATE INDEX recommended_game
ON review (game_id, recommended);

--The following EXPLAIN

EXPLAIN
SELECT *
FROM game_review_stats
WHERE game_id = 620;

--4. This covering index allows helpful and unhelpful review votes to be counted directly
CREATE INDEX review_helpful_votes
ON review_vote (review_id, helpful);

--The following EXPLAIN
EXPLAIN
SELECT
    COUNT(CASE WHEN helpful = 'Yes' THEN 1 END) AS helpful_votes,
    COUNT(CASE WHEN helpful = 'No' THEN 1 END) AS unhelpful_votes
FROM review_vote
WHERE review_id = 2180;

--5. This covering index avoids unnecessary game playtime row lookups and improves calculations
CREATE INDEX game_session_playtime
ON play_session (game_id, start_time, end_time);

--The following EXPLAIN

EXPLAIN
SELECT *
FROM game_playtime
WHERE game_id = 620;

--Users roles and permissions
--The roles of the database, the steam app user, store editor, customer support and the database admin
CREATE ROLE 'steam_app';

CREATE ROLE 'store_editor';

CREATE ROLE 'customer_support';

CREATE ROLE 'database_admin';

--Example users for each role
CREATE USER 'app_user'@'%' IDENTIFIED BY 'appuserpassword123';

CREATE USER 'evie_editor'@'%' IDENTIFIED BY 'editorpassword123';

CREATE USER 'matt_support'@'%' IDENTIFIED BY 'supportpassword123';

CREATE USER 'dan_admin'@'%' IDENTIFIED BY 'adminpassword123';

--Granting the roles to each user
GRANT 'steam_app' TO 'app_user'@'%';

GRANT 'store_editor' TO 'evie_editor'@'%';

GRANT 'customer_support' TO 'matt_support'@'%';

GRANT 'database_admin' TO 'dan_admin'@'%';

--Setting the default roles to each user
SET DEFAULT ROLE 'steam_app' TO 'app_user'@'%';

SET DEFAULT ROLE 'store_editor' TO 'evie_editor'@'%';

SET DEFAULT ROLE 'customer_support' TO 'matt_support'@'%';

SET DEFAULT ROLE 'database_admin' TO 'dan_admin'@'%';

--App has read only access to the game catalogue and player data
GRANT SELECT ON steam.game TO 'app_user'@'%';
GRANT SELECT ON steam.company TO 'app_user'@'%';
GRANT SELECT ON steam.genre TO 'app_user'@'%';
GRANT SELECT ON steam.category TO 'app_user'@'%';
GRANT SELECT ON steam.tag TO 'app_user'@'%';
GRANT SELECT ON steam.language TO 'app_user'@'%';
GRANT SELECT ON steam.game_company TO 'app_user'@'%';
GRANT SELECT ON steam.game_genre TO 'app_user'@'%';
GRANT SELECT ON steam.game_category TO 'app_user'@'%';
GRANT SELECT ON steam.game_tag TO 'app_user'@'%';
GRANT SELECT ON steam.game_language TO 'app_user'@'%';
GRANT SELECT ON steam.user TO 'app_user'@'%';
GRANT SELECT ON steam.wallet TO 'app_user'@'%';
GRANT SELECT ON steam.library TO 'app_user'@'%';
GRANT SELECT ON steam.wishlist TO 'app_user'@'%';
GRANT SELECT ON steam.play_session TO 'app_user'@'%';
GRANT SELECT ON steam.review TO 'app_user'@'%';
GRANT SELECT ON steam.review_vote TO 'app_user'@'%';
GRANT SELECT ON steam.review_comment TO 'app_user'@'%';
GRANT SELECT ON steam.user_game_tag TO 'app_user'@'%';
GRANT SELECT ON steam.friend_request TO 'app_user'@'%';

--Editors add and correct games, companies, genres, tags and languages, and change prices
GRANT SELECT, INSERT, UPDATE ON steam.game TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.company TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.genre TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.category TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.tag TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.language TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.game_company TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.game_genre TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.game_category TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.game_tag TO 'evie_editor'@'%';
GRANT SELECT, INSERT, UPDATE ON steam.game_language TO 'evie_editor'@'%';

--Customer support sees players accounts, purchases and wallets but not passwords
GRANT SELECT (id, full_name, email, bio, join_date, last_login) ON steam.user TO 'matt_support'@'%';
GRANT SELECT ON steam.wallet TO 'matt_support'@'%';
GRANT SELECT ON steam.library TO 'matt_support'@'%';
GRANT SELECT ON steam.game TO 'matt_support'@'%';

--Database admin has full access to everything
GRANT ALL PRIVILEGES ON steam.* TO 'dan_admin'@'%';

--This procedure helps delete a user and all their data
DELIMITER //

CREATE PROCEDURE delete_user(
    IN p_user_id BIGINT UNSIGNED
)
BEGIN
    DELETE FROM user
    WHERE id = p_user_id;
END //
DELIMITER ;

--This calls for a user to be deleted

CALL delete_user(16);