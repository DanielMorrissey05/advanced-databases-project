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