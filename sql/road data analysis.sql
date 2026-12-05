/*comparison by speed band*/
SELECT
    CASE WHEN light_conditions = 6 THEN 'darkness - no lighting'
        WHEN light_conditions = 1 THEN 'daylight'
    END AS light_group,
    CASE WHEN speed_limit IN (20, 30) THEN '20 to 30MPH' 
        WHEN speed_limit IN (40, 50) THEN '40 to 50MPH'
        WHEN speed_limit IN (60, 70) THEN '60 to national speed limit'
    END AS speed_band,
    /*CASE WHEN urban_or_rural_area = 1 THEN 'urban' 
        WHEN urban_or_rural_area = 2 THEN 'rural'
        WHEN urban_or_rural_area = 3 THEN 'unallocated'
        END AS type_of_road,*/
    COUNT(*) as collisions,
    SUM(CASE WHEN collision_severity IN (1, 2) THEN 1 ELSE 0 END) AS fatal_or_serious,
    ROUND(100.0 * SUM(CASE WHEN collision_severity IN (1, 2) THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_fatal_or_serious
    FROM collision
    WHERE light_conditions IN (1, 6) AND urban_or_rural_area = 2
    GROUP BY light_group, speed_band
    ORDER BY speed_band, light_group;

	
	/* daylight vs unlit on rural and urban roads */
SELECT
    CASE WHEN light_conditions = 6 THEN 'darkness - no lighting'
        WHEN light_conditions = 1 THEN 'daylight'
    END AS light_group,
    CASE WHEN urban_or_rural_area = 1 THEN 'urban' 
        WHEN urban_or_rural_area = 2 THEN 'rural'
        WHEN urban_or_rural_area = 3 THEN 'unallocated'
        END AS type_of_road,
    COUNT(*) as collisions,
    SUM(CASE WHEN collision_severity IN (1, 2) THEN 1 ELSE 0 END) AS fatal_or_serious,
    ROUND(100.0 * SUM(CASE WHEN collision_severity IN (1, 2) THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_fatal_or_serious
    FROM collision
    WHERE light_conditions IN (1, 6)
    GROUP BY light_group, type_of_road
    ORDER BY type_of_road, light_group;
	

	/* percentage of fatal or serious collisions under daylight vs darkness */
SELECT
    CASE WHEN light_conditions IN (4, 5, 6, 7) THEN 'darkness'
        WHEN light_conditions = 1 THEN 'daylight'
    END AS light_group,
    COUNT(*) as collisions,
    SUM(CASE WHEN collision_severity IN (1, 2) THEN 1 ELSE 0 END) AS fatal_or_serious,
    ROUND(100.0 * SUM(CASE WHEN collision_severity IN (1, 2) THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_fatal_or_serious
    FROM collision
    WHERE light_conditions IN (1, 4, 5, 6, 7)
    GROUP BY light_group;

/* Which vehicle type is linked with the most casualties */
SELECT 
	/*v.vehicle_type,
	COUNT(*) AS casualties,*/
	CASE WHEN ca.casualty_class = 1 THEN 'Driver or Rider'
		WHEN ca.casualty_class = 2 THEN 'Passenger'
		WHEN ca.casualty_class = 3 THEN 'Pedestrian'
	END AS road_users,
	CASE WHEN v.vehicle_type IS NULL THEN 'Unknown'
		WHEN v.vehicle_type = 1 THEN 'Pedal cycle'
		WHEN v.vehicle_type IN (2,3,4,5,23,97) THEN 'Motocycle'
		WHEN v.vehicle_type IN (8, 9) THEN 'car or taxi'
		WHEN v.vehicle_type IN (19, 20, 21, 98) THEN 'van or goods'
		WHEN v.vehicle_type IN (10, 11) THEN 'bus or coach'
		WHEN v.vehicle_type IN (16,17,18,22,90,99,103,104,105,106,108,109,110,113) THEN 'other'
	ELSE 'Unmapped code'
	END AS vehicle_band,
	COUNT(*) AS casualties,
	SUM(CASE WHEN ca.casualty_severity IN (1, 2) THEN 1 ELSE 0 END) AS fatal_or_serious,
	ROUND(100.0 * SUM(CASE WHEN ca.casualty_severity IN (1, 2) THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_fatal_or_serious
	FROM casualty ca
	LEFT JOIN vehicle v
       ON v.collision_index = ca.collision_index
      AND v.vehicle_reference = ca.vehicle_reference
	GROUP BY vehicle_band, road_users
	ORDER BY casualties DESC;

/*Rank the vehicle bands by fatal-or-serious share within each road user group (driver or rider, passenger, pedestrian).*/
WITH labelled AS (
    SELECT
        ca.casualty_severity,
        CASE WHEN ca.casualty_class = 1 THEN 'Driver or Rider'
			WHEN ca.casualty_class = 2 THEN 'Passenger'
			WHEN ca.casualty_class = 3 THEN 'Pedestrian'
		END AS road_user,
        CASE WHEN v.vehicle_type IS NULL THEN 'Unknown'
			WHEN v.vehicle_type = 1 THEN 'Pedal cycle'
			WHEN v.vehicle_type IN (2,3,4,5,23,97) THEN 'Motorcycle'
			WHEN v.vehicle_type IN (8, 9) THEN 'car or taxi'
			WHEN v.vehicle_type IN (19, 20, 21, 98) THEN 'van or goods'
			WHEN v.vehicle_type IN (10, 11) THEN 'bus or coach'
			WHEN v.vehicle_type IN (16,17,18,22,90,99,103,104,105,106,108,109,110,113) THEN 'other'
		ELSE 'Unmapped code'
		END AS vehicle_band
	FROM casualty ca
    LEFT JOIN vehicle v
           ON v.collision_index = ca.collision_index
          AND v.vehicle_reference = ca.vehicle_reference
),
summary AS (
	SELECT road_user, vehicle_band,
		COUNT(*) AS casualties,
		SUM(CASE WHEN casualty_severity IN (1, 2) THEN 1 ELSE 0 END) AS fatal_or_serious,
		ROUND(100.0 * SUM(CASE WHEN casualty_severity IN (1, 2) THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_fatal_or_serious
    FROM labelled
	WHERE vehicle_band <> 'Unknown'
	GROUP BY road_user, vehicle_band
	HAVING COUNT(*) >= 200
)
SELECT
    road_user,
    vehicle_band,
    casualties,
	pct_fatal_or_serious,
	RANK() OVER(PARTITION BY road_user ORDER BY pct_fatal_or_serious DESC) AS risk_rank
FROM summary
ORDER BY road_user, risk_rank;



/* unfiltered check: casualties by vehicle type sum to 127,883 including Unknown.*/
WITH labelled AS (
    SELECT
        ca.casualty_severity,
        CASE WHEN ca.casualty_class = 1 THEN 'Driver or Rider'
			WHEN ca.casualty_class = 2 THEN 'Passenger'
			WHEN ca.casualty_class = 3 THEN 'Pedestrian'
		END AS road_user,
        CASE WHEN v.vehicle_type IS NULL THEN 'Unknown'
		ELSE COALESCE(lt.label, 'Unmapped code')
		END AS vehicle_band
	FROM casualty ca
    LEFT JOIN vehicle v
           ON v.collision_index = ca.collision_index
          AND v.vehicle_reference = ca.vehicle_reference
	LEFT JOIN lu_vehicle_type lt
			ON lt.code = v.vehicle_type
),
summary AS (
	SELECT vehicle_band,
		COUNT(*) AS casualties,
		SUM(CASE WHEN casualty_severity IN (1, 2) THEN 1 ELSE 0 END) AS fatal_or_serious,
		ROUND(100.0 * SUM(CASE WHEN casualty_severity IN (1, 2) THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_fatal_or_serious
    FROM labelled
	
	GROUP BY  vehicle_band
	/*HAVING COUNT(*) >= 200*/
)
/*SELECT SUM(casualties) AS total_casualties FROM summary;*/
SELECT
    vehicle_band,
    casualties,
	pct_fatal_or_serious,
	RANK() OVER(ORDER BY pct_fatal_or_serious DESC) AS risk_rank
FROM summary
ORDER BY risk_rank;
