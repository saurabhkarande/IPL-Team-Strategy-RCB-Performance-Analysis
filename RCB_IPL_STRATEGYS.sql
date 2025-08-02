-- OBJECTIVE QUESTIONS

-- 1.	List the different dtypes of columns in table “ball_by_ball” (using information schema).
use ipl;
SELECT 
    COLUMN_NAME, DATA_TYPE
FROM
    information_schema.columns
WHERE
    TABLE_NAME = 'ball_by_ball';
    
-- 2. What is the total number of runs scored in 1st season by RCB (bonus: also include the extra runs using the extra runs table).
SELECT 
    'RCB' AS Team_Name,
    1 AS Season_Id,
    2008 AS Season_Year,
    COALESCE(SUM(b.Runs_Scored), 0) AS Runs_Scored,
    COALESCE(SUM(e.Extra_Runs), 0) AS Extra_Runs,
    COALESCE(SUM(b.Runs_Scored), 0) + COALESCE(SUM(e.Extra_Runs), 0) AS Total_Runs
FROM ball_by_ball b
JOIN matches m ON b.Match_Id = m.Match_Id
LEFT JOIN extra_runs e ON b.Match_Id = e.Match_Id AND b.Over_Id = e.Over_Id AND b.Ball_Id = e.Ball_Id
WHERE m.Season_Id = 6 AND b.Team_Batting = 2;


-- 3.How many players were more than the age of 25 during season 2014?

SELECT 
    COUNT(DISTINCT p.Player_Id) AS Number_of_Players_Above_25
FROM
    player p
    INNER JOIN player_match pm ON p.Player_Id = pm.Player_Id
    INNER JOIN matches m ON pm.Match_Id = m.Match_Id
WHERE
    YEAR(m.Match_Date) = 2014
    AND TIMESTAMPDIFF(YEAR, p.DOB, m.Match_Date) > 25;
    
-- 4.How many matches did RCB win in 2013?      

SELECT COUNT(*) AS RCB_Wins_2013
FROM matches m
JOIN team t ON m.Match_Winner = t.Team_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
AND YEAR(m.Match_Date) = 2013;
   


-- 5.	List top 10 players according to their strike rate in last 4 seasons

SELECT p.Player_Name,ROUND((SUM(b.Runs_Scored) / COUNT(*) * 100), 2) AS Strike_Rate
FROM  ball_by_ball b
JOIN matches m ON b.Match_Id = m.Match_Id
JOIN player p ON b.Striker = p.Player_Id
WHERE  m.Season_Id >= (SELECT MAX(Season_Id) - 3 FROM matches)
GROUP BY p.Player_Id, p.Player_Name
HAVING  COUNT(*) >= 50
ORDER BY Strike_Rate DESC
LIMIT 10;

-- 6.What are the average runs scored by each batsman considering all the seasons?

SELECT p.Player_Name,ROUND(SUM(b.Runs_Scored) / COUNT(DISTINCT b.Match_Id), 2) AS Avg_Runs_Per_Match
FROM ball_by_ball b
JOIN player p ON b.Striker = p.Player_Id
GROUP BY p.Player_Id, p.Player_Name
ORDER BY Avg_Runs_Per_Match DESC;


-- 7.What are the average wickets taken by each bowler considering all the seasons?

WITH AverageWickets as (
SELECT p.Player_Name,ROUND(COUNT(wt.Player_Out) / COUNT(DISTINCT ball.Match_Id),2) AS Average_Wickets
FROM player p
INNER JOIN ball_by_ball ball ON ball.Bowler = p.Player_Id
INNER JOIN wicket_taken wt ON wt.Match_Id = ball.Match_Id 
                          AND wt.Over_Id = ball.Over_Id 
                          AND wt.Ball_Id = ball.Ball_Id
GROUP BY p.Player_Name
ORDER BY Average_Wickets DESC)
SELECT Row_number() over() as `Rank`, Player_Name, Average_Wickets from AverageWickets;

-- 8.List all the players who have average runs scored greater than the overall average and who have taken wickets greater than the overall average?

WITH PlayerRuns AS (SELECT p.Player_Id,p.Player_Name,ROUND(SUM(b.Runs_Scored) / COUNT(DISTINCT b.Match_Id), 2) AS Avg_Runs
    FROM player p
	JOIN ball_by_ball b ON p.Player_Id = b.Striker
    GROUP BY p.Player_Id, p.Player_Name),
PlayerWickets AS (SELECT p.Player_Id,COUNT(w.Match_Id) AS Total_Wickets
    FROM player p
	JOIN ball_by_ball b ON p.Player_Id = b.Bowler
	JOIN wicket_taken w 
	on w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id AND w.Ball_Id = b.Ball_Id
    GROUP BY p.Player_Id),
OverallAverages AS (SELECT ROUND(AVG(Avg_Runs), 2) AS Overall_Avg_Runs
    FROM PlayerRuns),
OverallWickets AS (SELECT ROUND(AVG(Total_Wickets), 2) AS Overall_Avg_Wickets
    FROM PlayerWickets)
SELECT pr.Player_Name,pr.Avg_Runs,pw.Total_Wickets
FROM PlayerRuns pr
    JOIN PlayerWickets pw ON pr.Player_Id = pw.Player_Id
    CROSS JOIN OverallAverages oa
    CROSS JOIN OverallWickets ow
WHERE pr.Avg_Runs > oa.Overall_Avg_Runs
    AND pw.Total_Wickets > ow.Overall_Avg_Wickets
ORDER BY pr.Avg_Runs DESC, pw.Total_Wickets DESC;


-- 9.	Create a table rcb_record table that shows wins and losses of RCB in an individual venue.

WITH rcb_record AS (
SELECT
    v.Venue_Name,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins,
    SUM(CASE WHEN m.Match_Winner != t.Team_Id AND (m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id) THEN 1 ELSE 0 END) AS Loses
FROM matches m
INNER JOIN team t ON (t.Team_Name = 'Royal Challengers Bangalore')
INNER JOIN venue v ON m.Venue_Id = v.Venue_Id
WHERE (m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id)
GROUP BY v.Venue_Name)
SELECT Venue_Name,Total_Matches,Wins,Loses FROM rcb_record; 

-- 10.What is the impact of bowling style on wickets taken?

SELECT bs.Bowling_skill, COUNT(wt.Player_Out) AS Wickets_Taken
FROM player p
INNER JOIN bowling_style bs ON p.Bowling_skill = bs.Bowling_Id
INNER JOIN ball_by_ball ball ON p.Player_Id = ball.Bowler
INNER JOIN wicket_taken wt ON ball.Match_Id = wt.Match_Id AND ball.Over_Id = wt.Over_Id AND ball.Ball_Id = wt.Ball_Id
GROUP BY bs.Bowling_skill
ORDER BY Wickets_Taken DESC;

-- 11.Write the SQL query to provide a status of whether the performance of the team is better than the previous year's performance on the basis of the number of runs scored by the team in the season and the number of wickets taken ? 

WITH Team_Stats AS (SELECT m.Season_Id,b.Team_Batting AS Team_Id,SUM(b.Runs_Scored) AS Total_Runs,COUNT(w.Player_Out) AS Total_Wickets
FROM matches m
JOIN ball_by_ball b ON m.Match_Id = b.Match_Id
LEFT JOIN wicket_taken w  
        ON b.Match_Id = w.Match_Id 
        AND b.Over_Id = w.Over_Id 
        AND b.Ball_Id = w.Ball_Id
    GROUP BY m.Season_Id, b.Team_Batting),
Compare_Stats AS (SELECT curr.Season_Id,curr.Team_Id,curr.Total_Runs,curr.Total_Wickets,prev.Total_Runs AS Prev_Total_Runs,
prev.Total_Wickets AS Prev_Total_Wickets,
CASE
WHEN curr.Total_Runs > prev.Total_Runs AND curr.Total_Wickets > prev.Total_Wickets THEN 'Better'
WHEN curr.Total_Runs = prev.Total_Runs AND curr.Total_Wickets = prev.Total_Wickets THEN 'Same'
WHEN (curr.Total_Runs > prev.Total_Runs AND curr.Total_Wickets = prev.Total_Wickets) 
OR (curr.Total_Runs = prev.Total_Runs AND curr.Total_Wickets > prev.Total_Wickets) THEN 'Mixed'
ELSE 'Worse'
END AS Performance_Status
FROM Team_Stats curr
JOIN Team_Stats prev 
ON curr.Team_Id = prev.Team_Id AND curr.Season_Id = prev.Season_Id + 1
)
SELECT * FROM Compare_Stats;


-- 12.Can you derive more KPIs for the team strategy?

-- Top order stability

WITH Top_Order_Stats AS (SELECT m.Match_Id, t.Team_Name, 
        SUM(CASE WHEN ball.Striker_Batting_Position <= 3 THEN ball.Runs_Scored ELSE 0 END) AS Top_Order_Runs,
        SUM(ball.Runs_Scored) AS Match_Total_Runs
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    INNER JOIN team t ON t.Team_Id = ball.Team_Batting
    WHERE t.Team_Name = 'Royal Challengers Bangalore'
    GROUP BY m.Match_Id, t.Team_Name
)
SELECT Team_Name,ROUND(AVG((Top_Order_Runs * 100.0) / Match_Total_Runs), 2) AS Avg_Top_Order_Contribution
FROM Top_Order_Stats
GROUP BY Team_Name;

    
-- Batting performances

WITH Powerplay_Stats AS (SELECT m.Match_Id, t.Team_Name, SUM(ball.Runs_Scored) AS Powerplay_Runs,
        COUNT(CASE WHEN wt.Player_Out IS NOT NULL THEN 1 END) AS Wickets_Lost
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    INNER JOIN team t ON t.Team_Id = ball.Team_Batting
    LEFT JOIN wicket_taken wt ON ball.Match_Id = wt.Match_Id 
        AND ball.Over_Id = wt.Over_Id AND ball.Ball_Id = wt.Ball_Id
    WHERE ball.Over_Id BETWEEN 1 AND 6 
        AND t.Team_Name = 'Royal Challengers Bangalore'
    GROUP BY m.Match_Id, t.Team_Name
),
Death_Overs_Stats AS (SELECT m.Match_Id, t.Team_Name,SUM(ball.Runs_Scored) AS Death_Overs_Runs,COUNT(ball.Ball_Id) AS Balls_Faced
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    INNER JOIN team t ON t.Team_Id = ball.Team_Batting
    WHERE ball.Over_Id BETWEEN 17 AND 20 
        AND t.Team_Name = 'Royal Challengers Bangalore'
    GROUP BY m.Match_Id, t.Team_Name
),
Boundary_Stats AS (SELECT m.Match_Id, t.Team_Name,SUM(CASE WHEN ball.Runs_Scored IN (4, 6) THEN 1 ELSE 0 END) AS Boundaries,
        COUNT(ball.Ball_Id) AS Total_Balls
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    INNER JOIN team t ON t.Team_Id = ball.Team_Batting
    WHERE t.Team_Name = 'Royal Challengers Bangalore'
    GROUP BY m.Match_Id, t.Team_Name
)
SELECT 
    p.Team_Name, 
    ROUND(AVG(p.Powerplay_Runs), 2) AS Avg_Powerplay_Runs,
    ROUND(AVG(p.Wickets_Lost), 2) AS Avg_Wickets_Lost_Powerplay,
    ROUND(AVG(d.Death_Overs_Runs * 100.0 / NULLIF(d.Balls_Faced, 0)), 2) AS Avg_Death_Overs_Strike_Rate,
    ROUND(AVG(b.Boundaries), 2) AS Avg_Boundaries_Per_Match,
    ROUND(AVG(NULLIF(b.Total_Balls, 0) / NULLIF(b.Boundaries, 0)), 2) AS Boundary_Per_Ball
FROM Powerplay_Stats p
JOIN Death_Overs_Stats d ON p.Match_Id = d.Match_Id
JOIN Boundary_Stats b ON p.Match_Id = b.Match_Id
GROUP BY p.Team_Name;

-- different phase economy (bowling performances)

WITH Powerplay_Economy AS (SELECT m.Match_Id,SUM(ball.Runs_Scored) AS Total_Runs_Scored,COUNT(DISTINCT ball.Over_Id) AS Total_Overs
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    WHERE ball.Over_Id BETWEEN 1 AND 6
	AND ball.Team_Bowling = 2  -- RCB's Team_Id
    GROUP BY m.Match_Id
),
Middle_Overs_Economy AS (SELECT m.Match_Id, SUM(ball.Runs_Scored) AS Total_Runs_Scored,COUNT(DISTINCT ball.Over_Id) AS Total_Overs
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    WHERE ball.Over_Id BETWEEN 7 AND 15
      AND ball.Team_Bowling = 2
    GROUP BY m.Match_Id
),
Death_Overs_Economy AS (SELECT m.Match_Id, SUM(ball.Runs_Scored) AS Total_Runs_Scored,COUNT(DISTINCT ball.Over_Id) AS Total_Overs
    FROM matches m
    INNER JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    WHERE ball.Over_Id BETWEEN 16 AND 20
      AND ball.Team_Bowling = 2
    GROUP BY m.Match_Id
)
SELECT 
    ROUND(AVG(Powerplay.Total_Runs_Scored / NULLIF(Powerplay.Total_Overs, 0)), 2) AS Avg_Powerplay_Economy,
    ROUND(AVG(Middle.Total_Runs_Scored / NULLIF(Middle.Total_Overs, 0)), 2) AS Avg_Middle_Overs_Economy,
    ROUND(AVG(Death.Total_Runs_Scored / NULLIF(Death.Total_Overs, 0)), 2) AS Avg_Death_Overs_Economy
FROM Powerplay_Economy Powerplay
JOIN Middle_Overs_Economy Middle ON Powerplay.Match_Id = Middle.Match_Id
JOIN Death_Overs_Economy Death ON Powerplay.Match_Id = Death.Match_Id;



-- 13.	Using SQL, write a query to find out average wickets taken by each bowler in each venue. Also rank the gender according to the average value.

WITH AvgWicketsPerVenue AS (SELECT p.Player_Id,p.Player_Name,v.Venue_Name,
        COUNT(wt.Player_Out) AS Total_Wickets, 
        COUNT(DISTINCT m.Match_Id) AS Total_Matches,
        (COUNT(wt.Player_Out) / COUNT(DISTINCT m.Match_Id)) AS Avg_Wickets
    FROM player p
    INNER JOIN ball_by_ball ball ON p.Player_Id = ball.Bowler
    INNER JOIN matches m ON ball.Match_Id = m.Match_Id
    INNER JOIN wicket_taken wt ON ball.Match_Id = wt.Match_Id 
                               AND ball.Over_Id = wt.Over_Id 
                               AND ball.Ball_Id = wt.Ball_Id
    INNER JOIN venue v ON m.Venue_Id = v.Venue_Id
    WHERE wt.Kind_Out <> 3
    GROUP BY p.Player_Id, p.Player_Name, v.Venue_Name
)
SELECT Player_Id,Player_Name,Venue_Name,Total_Wickets,Total_Matches,Avg_Wickets,
    RANK() OVER (ORDER BY Avg_Wickets DESC) AS Wicket_Rank
FROM AvgWicketsPerVenue
ORDER BY Wicket_Rank;

-- 14.Which of the given players have consistently performed well in past seasons? (will you use any visualization to solve the problem)?

WITH Player_Season_Performance AS (SELECT p.Player_Name,s.Season_Year,
        SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) AS Total_Runs,
        COUNT(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 END) AS Total_Wickets,
        COUNT(DISTINCT m.Match_Id) AS Matches_Played
    FROM player p LEFT JOIN ball_by_ball ball ON p.Player_Id = ball.Striker OR p.Player_Id = ball.Bowler
    LEFT JOIN wicket_taken wt ON wt.Match_Id = ball.Match_Id 
                               AND wt.Over_Id = ball.Over_Id 
                               AND wt.Ball_Id = ball.Ball_Id
    LEFT JOIN matches m ON m.Match_Id = ball.Match_Id
    LEFT JOIN season s ON s.Season_Id = m.Season_Id
    GROUP BY p.Player_Name, s.Season_Year
),
Player_Stats AS (SELECT Player_Name,AVG(Total_Runs) AS Avg_Runs_Per_Season,AVG(Total_Wickets) AS Avg_Wickets_Per_Season,
        COUNT(Season_Year) AS Seasons_Played
    FROM Player_Season_Performance
    GROUP BY Player_Name
)
SELECT 
ROW_NUMBER() OVER () AS `Rank`,
Player_Name,
ROUND(Avg_Runs_Per_Season, 2) AS Avg_Runs_Per_Season,
ROUND(Avg_Wickets_Per_Season, 2) AS Avg_Wickets_Per_Season,
Seasons_Played
FROM Player_Stats
ORDER BY Avg_Runs_Per_Season DESC, Avg_Wickets_Per_Season DESC
LIMIT 10;

-- 15.Are there players whose performance is more suited to specific venues or conditions? (how would you present this using charts?) 

WITH Player_Venue_Performance AS (SELECT p.Player_Name,v.Venue_Name,
        SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) AS Total_Runs,
        COUNT(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 END) AS Total_Wickets,
        COUNT(DISTINCT m.Match_Id) AS Matches_Played
    FROM player p
    LEFT JOIN ball_by_ball ball ON p.Player_Id = ball.Striker OR p.Player_Id = ball.Bowler
    LEFT JOIN wicket_taken wt ON wt.Match_Id = ball.Match_Id 
                               AND wt.Over_Id = ball.Over_Id 
                               AND wt.Ball_Id = ball.Ball_Id
    LEFT JOIN matches m ON m.Match_Id = ball.Match_Id
    LEFT JOIN venue v ON v.Venue_Id = m.Venue_Id
    GROUP BY p.Player_Name, v.Venue_Name
)
SELECT Player_Name,Venue_Name,ROUND(SUM(Total_Runs) / NULLIF(SUM(Matches_Played), 0), 2) AS Avg_Runs_Per_Match,
    ROUND(SUM(Total_Wickets) / NULLIF(SUM(Matches_Played), 0), 2) AS Avg_Wickets_Per_Match,
    SUM(Matches_Played) AS Matches_At_Venue
FROM Player_Venue_Performance
GROUP BY Player_Name, Venue_Name
ORDER BY Player_Name, Avg_Runs_Per_Match DESC;



-- SUBJECTIVE QUESTIONS

-- 1.	How does toss decision have affected the result of the match ? (which visualisations could be used to better present your answer) And is the impact limited to only specific venues?

WITH Toss_Win_Stats AS (SELECT v.Venue_Name, td.Toss_Name AS Toss_Decision, COUNT(*) AS Total_Matches,
           SUM(CASE WHEN m.Match_Winner = m.Toss_Winner THEN 1 ELSE 0 END) AS Matches_Won_After_Toss,
           ROUND((SUM(CASE WHEN m.Match_Winner = m.Toss_Winner THEN 1 ELSE 0 END) / COUNT(*)) * 100, 2) AS Win_Percentage
    FROM matches m
    INNER JOIN toss_decision td ON m.Toss_Decide = td.Toss_Id
    INNER JOIN venue v ON m.Venue_Id = v.Venue_Id
    GROUP BY v.Venue_Name, td.Toss_Name
)
SELECT ROW_NUMBER() OVER (ORDER BY Win_Percentage DESC, Total_Matches DESC) AS S_No,
    Venue_Name, 
    Toss_Decision, 
    Total_Matches, 
    Matches_Won_After_Toss, 
    Win_Percentage
FROM Toss_Win_Stats
WHERE Total_Matches >= 10
ORDER BY Win_Percentage DESC, Total_Matches DESC;

-- 2.Suggest some of the players who would be best fit for the team?

WITH Player_Stats AS (
    SELECT p.Player_Name, t.Team_Name, 
           SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) AS Total_Runs, 
           SUM(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 ELSE 0 END) AS Total_Wickets_Taken,
           COUNT(DISTINCT m.Match_Id) AS Matches_Played
    FROM player p
    JOIN player_match pm ON p.Player_Id = pm.Player_Id
    JOIN team t ON pm.Team_Id = t.Team_Id
    JOIN matches m ON pm.Match_Id = m.Match_Id
    LEFT JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    LEFT JOIN wicket_taken wt ON ball.Match_Id = wt.Match_Id AND ball.Over_Id = wt.Over_Id AND ball.Ball_Id = wt.Ball_Id
    WHERE ball.Striker = p.Player_Id OR ball.Bowler = p.Player_Id
    GROUP BY p.Player_Name, t.Team_Name
    HAVING Total_Runs > 2000 OR Total_Wickets_Taken > 100
)
SELECT Player_Name, Team_Name, Total_Runs, Total_Wickets_Taken, Matches_Played
FROM Player_Stats
ORDER BY Total_Runs DESC, Total_Wickets_Taken DESC
LIMIT 10;


-- 3.	What are some of the parameters that should be focused on while selecting the players?


WITH PlayerStats AS (SELECT p.Player_Name,
-- Batting Metrics
    SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) AS Total_Runs,
    ROUND(
      SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) /
      NULLIF(COUNT(DISTINCT CASE WHEN ball.Striker = p.Player_Id THEN ball.Match_Id END), 0),
      2
    ) AS Avg_Runs_Per_Match,
    ROUND(
      (SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) /
      NULLIF(COUNT(CASE WHEN ball.Striker = p.Player_Id THEN 1 END), 0)) * 100,
      2
    ) AS Strike_Rate,

    -- Bowling Metrics
    COUNT(DISTINCT CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN wt.Match_Id * 1000 + wt.Over_Id * 10 + wt.Ball_Id END) AS Total_Wickets,
    ROUND(
      SUM(CASE WHEN ball.Bowler = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) /
      NULLIF(COUNT(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 END), 0),
      2
    ) AS Bowling_Avg,
    ROUND(
      NULLIF(COUNT(CASE WHEN ball.Bowler = p.Player_Id THEN 1 END) /
      NULLIF(COUNT(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 END), 0), 0),
      2
    ) AS Bowling_Strike_Rate

  FROM player p
  LEFT JOIN ball_by_ball ball ON p.Player_Id = ball.Striker OR p.Player_Id = ball.Bowler
  LEFT JOIN wicket_taken wt ON ball.Match_Id = wt.Match_Id AND ball.Over_Id = wt.Over_Id AND ball.Ball_Id = wt.Ball_Id
  GROUP BY p.Player_Name
  ORDER BY Total_Runs DESC
  LIMIT 10
)
SELECT * FROM PlayerStats;


-- 4.	Which players offer versatility in their skills and can contribute effectively with both bat and ball? (can you visualize the data for the same)?

WITH Player_Performance AS (SELECT p.Player_Name,
        SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) AS Total_Runs,
        SUM(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 ELSE 0 END) AS Total_Wickets,
        ROUND(SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Runs_Per_Match,
        ROUND(SUM(CASE WHEN ball.Bowler = p.Player_Id AND wt.Player_Out IS NOT NULL THEN 1 ELSE 0 END) / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Wickets_Per_Match
    FROM player p
    LEFT JOIN ball_by_ball ball ON p.Player_Id = ball.Striker OR p.Player_Id = ball.Bowler
    LEFT JOIN wicket_taken wt ON wt.Match_Id = ball.Match_Id AND wt.Over_Id = ball.Over_Id AND wt.Ball_Id = ball.Ball_Id
    LEFT JOIN matches m ON m.Match_Id = ball.Match_Id
    GROUP BY p.Player_Name
    HAVING Total_Runs >= 500 AND Total_Wickets >= 30
)
SELECT 
    Player_Name, 
    Total_Runs, 
    Total_Wickets, 
    Avg_Runs_Per_Match, 
    Avg_Wickets_Per_Match
FROM Player_Performance
ORDER BY Total_Wickets DESC, Total_Runs DESC;


-- 5.	Are there players whose presence positively influences the morale and performance of the team? (justify your answer using visualisation)

-- Step 1: Calculate the team's win percentage with each player
WITH PlayerWinStats AS (
    SELECT p.Player_Name, pm.Team_Id, COUNT(m.Match_Id) AS Total_Matches, 
           SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) AS Matches_Won
    FROM player p
    INNER JOIN player_match pm ON p.Player_Id = pm.Player_Id
    INNER JOIN matches m ON pm.Match_Id = m.Match_Id
    WHERE m.Outcome_type = 1 -- considering only completed matches
    GROUP BY p.Player_Name, pm.Team_Id
),
-- Step 2: Calculate Win Percentage for each player
PlayerWinPercentage AS (
    SELECT pws.Player_Name, pws.Team_Id, pws.Total_Matches, pws.Matches_Won, 
           ROUND((pws.Matches_Won / NULLIF(pws.Total_Matches, 0)) * 100, 2) AS Win_Percentage
    FROM PlayerWinStats pws
    WHERE pws.Total_Matches > 5 -- consider players with more than 5 matches
)
-- Step 3: Combine Player Performance (runs scored, wickets taken, etc.)
SELECT pwp.Player_Name, t.Team_Name, pwp.Total_Matches, pwp.Matches_Won, 
       pwp.Win_Percentage
FROM PlayerWinPercentage pwp
INNER JOIN team t ON pwp.Team_Id = t.Team_Id
ORDER BY Win_Percentage DESC
LIMIT 15;

-- 6.	What would you suggest to RCB before going to the mega auction? 
SELECT 
  t.team_name,
  
  -- Overall Batting
  ROUND(SUM(CASE WHEN bb.innings_no IS NOT NULL THEN bb.runs_scored END) / COUNT(DISTINCT bb.match_id), 2) AS overall_avg_runs,
  ROUND(100.0 * SUM(bb.runs_scored) / COUNT(bb.ball_id), 2) AS overall_strike_rate,
  
  -- Bowling Overall
  ROUND(COUNT(wt.player_out) / COUNT(DISTINCT bb.match_id), 2) AS avg_wickets_taken,
  ROUND(SUM(bb.runs_scored) / COUNT(DISTINCT CONCAT(bb.match_id, bb.over_id)), 2) AS economy_rate,
  
  -- Powerplay Batting Avg
  ROUND(SUM(CASE WHEN bb.over_id BETWEEN 1 AND 6 THEN bb.runs_scored ELSE 0 END) / 
        NULLIF(COUNT(DISTINCT CASE WHEN bb.over_id BETWEEN 1 AND 6 THEN bb.match_id END), 0), 2) AS powerplay_avg_runs,
  
  -- Death Overs Bowling Economy
  ROUND(SUM(CASE WHEN bb.over_id BETWEEN 16 AND 20 THEN bb.runs_scored ELSE 0 END) / 
        NULLIF(COUNT(DISTINCT CASE WHEN bb.over_id BETWEEN 16 AND 20 THEN CONCAT(bb.match_id, bb.over_id) END), 0), 2) AS death_overs_economy,
  
  -- All-Rounder Contributions (runs scored by bowlers)
  ROUND(SUM(CASE WHEN bb.striker IN (SELECT DISTINCT bowler FROM ball_by_ball) THEN bb.runs_scored ELSE 0 END) / 
        NULLIF(COUNT(DISTINCT bb.match_id), 0), 2) AS allrounder_avg_runs

FROM ball_by_ball bb
JOIN team t ON bb.team_batting = t.team_id
LEFT JOIN wicket_taken wt 
  ON bb.match_id = wt.match_id 
  AND bb.innings_no = wt.innings_no 
  AND bb.over_id = wt.over_id 
  AND bb.ball_id = wt.ball_id
GROUP BY t.team_name
ORDER BY overall_avg_runs DESC;

-- 7.	What do you think could be the factors contributing to the high-scoring matches and the impact on viewership and team strategies?

WITH match_winner_list AS (
    SELECT match_id, match_winner 
    FROM matches
),

match_winners_score AS (
    SELECT 
        bb.match_id,
        t.team_name,
        SUM(bb.runs_scored) AS runs_scored
    FROM ball_by_ball bb
    JOIN match_winner_list mw 
        ON bb.match_id = mw.match_id AND bb.team_batting = mw.match_winner
    JOIN team t 
        ON t.team_id = bb.team_batting
    GROUP BY bb.match_id, t.team_name
),

high_scoring_matches AS (
    SELECT match_id 
    FROM match_winners_score
    WHERE runs_scored > (SELECT AVG(runs_scored) FROM match_winners_score)
),

venue_summary AS (
    SELECT 
        v.venue_name,
        COUNT(DISTINCT bb.match_id) AS high_score_match_count,
        SUM(CASE WHEN bb.runs_scored = 4 THEN 1 ELSE 0 END) AS total_fours,
        SUM(CASE WHEN bb.runs_scored = 6 THEN 1 ELSE 0 END) AS total_sixes,
        COUNT(wt.player_out) AS total_wickets
    FROM ball_by_ball bb
    JOIN matches m ON m.match_id = bb.match_id
    JOIN venue v ON v.venue_id = m.venue_id
    LEFT JOIN wicket_taken wt 
        ON bb.match_id = wt.match_id 
        AND bb.innings_no = wt.innings_no 
        AND bb.over_id = wt.over_id 
        AND bb.ball_id = wt.ball_id
    WHERE bb.match_id IN (SELECT match_id FROM high_scoring_matches)
    GROUP BY v.venue_name
)

SELECT 
    venue_name,
    high_score_match_count AS total_matches,
    total_fours,
    total_sixes,
    total_wickets,
    ROUND(total_fours * 1.0 / high_score_match_count, 1) AS avg_fours_per_match,
    ROUND(total_sixes * 1.0 / high_score_match_count, 1) AS avg_sixes_per_match,
    ROUND(total_wickets * 1.0 / high_score_match_count, 1) AS avg_wickets_per_match
FROM venue_summary
ORDER BY avg_sixes_per_match DESC
LIMIT 10;


-- 8.	Analyze the impact of home ground advantage on team performance and identify strategies to maximize this advantage for RCB.

WITH HomeMatches AS (
    SELECT t.Team_Name, v.Venue_Name, COUNT(*) AS Matches_Played,
           SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins
    FROM matches m
    JOIN team t ON t.Team_Id IN (m.Team_1, m.Team_2)
    JOIN venue v ON m.Venue_Id = v.Venue_Id
    WHERE t.Team_Id = m.Team_1 OR t.Team_Id = m.Team_2 
    GROUP BY t.Team_Name, v.Venue_Name
),
WinPercentage AS (
    SELECT Team_Name, Venue_Name, Matches_Played, Wins,
           (1.0 * Wins / Matches_Played) * 100 AS Win_Percentage
    FROM HomeMatches
)
SELECT Team_Name, Venue_Name, Matches_Played, Wins, Win_Percentage
FROM WinPercentage
WHERE Win_Percentage > 0
AND Venue_Name = 'M Chinnaswamy Stadium'
ORDER BY Win_Percentage DESC;

-- 8.	Analyze the impact of home-ground advantage on team performance and identify strategies to maximize this advantage for RCB.

WITH rcb_team AS (
  SELECT team_id FROM team WHERE team_name = 'Royal Challengers Bangalore'
),
rcb_matches AS (
  SELECT 
    s.season_year,
    m.match_id,
    m.toss_decide,
    m.toss_winner,
    m.match_winner,
    v.venue_name,
    c.city_name,
    rcb.team_id AS rcb_id
  FROM matches m
  JOIN venue v ON m.venue_id = v.venue_id 
  JOIN city c ON v.city_id = c.city_id
  JOIN season s ON s.season_id = m.season_id
  JOIN rcb_team rcb
  JOIN team t1 ON t1.team_id = m.team_1
  JOIN team t2 ON t2.team_id = m.team_2
  WHERE t1.team_id = rcb.team_id OR t2.team_id = rcb.team_id
),
home_away_stats AS (
  SELECT 
    *,
    CASE 
      WHEN city_name = 'Bangalore' THEN 'Home'
      ELSE 'Away'
    END AS location_type
  FROM rcb_matches
)
SELECT
  season_year,
  
  ROUND(100.0 * 
    SUM(CASE WHEN location_type = 'Home' AND match_winner = rcb_id THEN 1 ELSE 0 END) / 
    NULLIF(SUM(CASE WHEN location_type = 'Home' THEN 1 ELSE 0 END), 0), 
  2) AS homeground_win_percentage,

  ROUND(100.0 * 
    SUM(CASE WHEN location_type = 'Away' AND match_winner = rcb_id THEN 1 ELSE 0 END) / 
    NULLIF(SUM(CASE WHEN location_type = 'Away' THEN 1 ELSE 0 END), 0), 
  2) AS away_win_percentage,

  ROUND(100.0 * SUM(CASE 
    WHEN 
      (toss_winner = rcb_id AND toss_decide = 1 AND match_winner = rcb_id) OR 
      (toss_winner <> rcb_id AND toss_decide = 2 AND match_winner = rcb_id) 
    THEN 1 ELSE 0 END) / 
    NULLIF(
      SUM(CASE WHEN toss_winner = rcb_id AND toss_decide = 1 THEN 1 ELSE 0 END) + 
      SUM(CASE WHEN toss_winner <> rcb_id AND toss_decide = 2 THEN 1 ELSE 0 END), 0), 
  2) AS bowl_first_win_percentage,

  ROUND(100.0 * SUM(CASE 
    WHEN 
      (toss_winner = rcb_id AND toss_decide = 2 AND match_winner = rcb_id) OR 
      (toss_winner <> rcb_id AND toss_decide = 1 AND match_winner = rcb_id) 
    THEN 1 ELSE 0 END) / 
    NULLIF(
      SUM(CASE WHEN toss_winner = rcb_id AND toss_decide = 2 THEN 1 ELSE 0 END) + 
      SUM(CASE WHEN toss_winner <> rcb_id AND toss_decide = 1 THEN 1 ELSE 0 END), 0), 
  2) AS bat_first_win_percentage

FROM home_away_stats
GROUP BY season_year;


-- 9.	Come up with a visual and analytical analysis with the RCB past seasons performance and potential reasons for them not winning a trophy.

-- Season wise performance
WITH RCB_Performance AS (
    SELECT m.Season_Id, COUNT(m.Match_Id) AS Matches_Played,
           SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Matches_Won,
           (COUNT(m.Match_Id) - SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END)) AS Matches_Lost,
           (SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) / COUNT(m.Match_Id)) * 100 AS Win_Percentage
    FROM matches m
    INNER JOIN team t ON (t.Team_Id = m.Team_1 OR t.Team_Id = m.Team_2)
    WHERE t.Team_Name = 'Royal Challengers Bangalore'
    GROUP BY m.Season_Id
)
SELECT s.Season_Year, rp.Matches_Played, rp.Matches_Won, rp.Matches_Lost, rp.Win_Percentage
FROM RCB_Performance rp
INNER JOIN season s ON rp.Season_Id = s.Season_Id
ORDER BY s.Season_Year;

-- Venue wise performance
WITH VenuePerformance AS (
    SELECT v.Venue_Name, COUNT(*) AS Matches_Played,
           SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins
    FROM matches m
    JOIN team t ON t.Team_Id IN (m.Team_1, m.Team_2)
    JOIN venue v ON m.Venue_Id = v.Venue_Id
    WHERE (t.Team_Id = m.Team_1 OR t.Team_Id = m.Team_2)
      AND t.Team_Name = 'Royal Challengers Bangalore'  -- Only consider RCB's matches
    GROUP BY v.Venue_Name
),
WinPercentage AS (
    SELECT Venue_Name, Matches_Played, Wins,
           (1.0 * Wins / Matches_Played) * 100 AS Win_Percentage
    FROM VenuePerformance
)
SELECT Venue_Name, Matches_Played, Wins, Win_Percentage
FROM WinPercentage
ORDER BY Win_Percentage DESC;

-- Home and away performance

WITH VenuePerformance AS (
    SELECT 
        CASE WHEN v.Venue_Name = 'M Chinnaswamy Stadium' THEN 'M Chinnaswamy Stadium'
		ELSE 'Away or Neutral Venue' END AS Venue_Category,
        COUNT(*) AS Matches_Played,
        SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins
    FROM matches m
    JOIN team t ON t.Team_Id IN (m.Team_1, m.Team_2)
    JOIN venue v ON m.Venue_Id = v.Venue_Id
    WHERE (t.Team_Id = m.Team_1 OR t.Team_Id = m.Team_2)
      AND t.Team_Name = 'Royal Challengers Bangalore'  -- Only consider RCB's matches
    GROUP BY 
        CASE WHEN v.Venue_Name = 'M Chinnaswamy Stadium' THEN 'M Chinnaswamy Stadium'
		ELSE 'Away or Neutral Venue' END
),
WinPercentage AS (
    SELECT 
        Venue_Category, Matches_Played, Wins,
        (1.0 * Wins / Matches_Played) * 100 AS Win_Percentage
    FROM VenuePerformance
)
SELECT 
    Venue_Category, Matches_Played, Wins,Win_Percentage
FROM WinPercentage
ORDER BY Venue_Category DESC;

-- Chasing vs Defending

WITH MatchRecords AS (
    SELECT 
        t.Team_Name,
        CASE 
            WHEN (m.Team_1 = t.Team_Id AND m.Toss_Winner = m.Team_1 AND m.Toss_Decide = 'bat') OR 
                 (m.Team_2 = t.Team_Id AND m.Toss_Winner = m.Team_2 AND m.Toss_Decide = 'bat') THEN 'Batting First'
            WHEN (m.Team_1 = t.Team_Id AND m.Toss_Winner = m.Team_1 AND m.Toss_Decide = 'field') OR 
                 (m.Team_2 = t.Team_Id AND m.Toss_Winner = m.Team_2 AND m.Toss_Decide = 'field') THEN 'Batting Second'
            ELSE 
                CASE WHEN m.Team_1 = t.Team_Id THEN 'Batting First'WHEN m.Team_2 = t.Team_Id THEN 'Batting Second'
                END
        END AS Game_Strategy,
        COUNT(*) AS Matches_Played,
        SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins
    FROM matches m
    JOIN team t ON t.Team_Id IN (m.Team_1, m.Team_2)
    WHERE t.Team_Name = 'Royal Challengers Bangalore'  -- Filter for RCB matches only
    GROUP BY t.Team_Name, Game_Strategy
),
WinPercentage AS (
    SELECT 
        Team_Name, Game_Strategy,Matches_Played,Wins,
        (1.0 * Wins / Matches_Played) * 100 AS Win_Percentage
    FROM MatchRecords
)
SELECT 
    Team_Name, Game_Strategy, Matches_Played, Wins, Win_Percentage
FROM WinPercentage
ORDER BY Win_Percentage DESC;

-- Performance of Key Players Across Season

WITH PlayerPerformance AS (
    SELECT 
        p.Player_Name,
        m.Season_Id,
        SUM(CASE WHEN ball.Striker = p.Player_Id THEN ball.Runs_Scored ELSE 0 END) AS Total_Runs
    FROM player p
    JOIN player_match pm ON p.Player_Id = pm.Player_Id
    JOIN team t ON pm.Team_Id = t.Team_Id
    JOIN matches m ON pm.Match_Id = m.Match_Id
    JOIN ball_by_ball ball ON m.Match_Id = ball.Match_Id
    WHERE t.Team_Name = 'Royal Challengers Bangalore'
    GROUP BY p.Player_Name, m.Season_Id
)
SELECT 
    Player_Name, 
    Season_Id,
    Total_Runs
FROM PlayerPerformance
ORDER BY Total_Runs DESC;


-- 11.	In the "Match" table, some entries in the "Opponent_Team" column are incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all occurrences of "Delhi_Capitals" with "Delhi_Daredevils".

UPDATE team
SET team_name = 'Delhi Daredevils'
WHERE team_id = 7;


