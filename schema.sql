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
    recommended ENUM('Yes', 'No') NOT NULL,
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
CREATE ROLE IF NOT EXISTS 'steam_app';

CREATE ROLE IF NOT EXISTS 'store_editor';

CREATE ROLE IF NOT EXISTS 'customer_support';

CREATE ROLE IF NOT EXISTS 'database_admin';

--Example users for each role
CREATE USER IF NOT EXISTS 'steam_app'@'localhost' IDENTIFIED BY 'appuserpassword123';

CREATE USER IF NOT EXISTS 'store_editor'@'localhost' IDENTIFIED BY 'editorpassword123';

CREATE USER IF NOT EXISTS 'customer_support'@'localhost' IDENTIFIED BY 'supportpassword123';

CREATE USER IF NOT EXISTS 'database_admin'@'localhost' IDENTIFIED BY 'adminpassword123';

--Granting the roles to each user
GRANT 'steam_app' TO 'steam_app'@'localhost';

GRANT 'store_editor' TO 'store_editor'@'localhost';

GRANT 'customer_support' TO 'customer_support'@'localhost';

GRANT 'database_admin' TO 'database_admin'@'localhost';

--Setting the default roles to each user
SET DEFAULT ROLE 'steam_app' TO 'steam_app'@'localhost';

SET DEFAULT ROLE 'store_editor' TO 'store_editor'@'localhost';

SET DEFAULT ROLE 'customer_support' TO 'customer_support'@'localhost';

SET DEFAULT ROLE 'database_admin' TO 'database_admin'@'localhost';