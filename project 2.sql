create database hotel_db
 

---creating file format

CREATE OR REPLACE FILE FORMAT ff_csv
TYPE = 'CSV'
FIELD_OPTIONALLY_ENCLOSED_BY = '"'
SKIP_HEADER = 1
NULL_IF = ('NULL', 'null', ' ');


create or replace stage  stage_hotel_booking
file_format=ff_csv

create or replace TABLE Bronze_hotel_booking(
    BOOKING_ID STRING,
    HOTEL_ID STRING,
    HOTEL_CITY STRING,
    CUSTOMER_ID STRING,
    CUSTOMER_NAME STRING,
    CUSTOMER_EMAIL STRING,
    CHECK_IN_DATE DATE,
    CHECK_OUT_DATE DATE,
    ROOM_TYPE STRING,
    NUM_GUESTS STRING,
    TOTAL_AMOUNT STRING,
    CURRENCY STRING,
    BOOKING_STATUS STRING
);

copy into Bronze_hotel_booking
from @stage_hotel_booking
FILE_FORMAT=(FORMAT_NAME=ff_csv)
ON_ERROR='CONTINUE'


SELECT * FROM  Bronze_hotel_booking
LIMIT 10;

CREATE OR REPLACE TABLE SILVER_hotel_booking(
BOOKING_ID VARCHAR,
HOTEL_ID VARCHAR,
HOTEL_CITY VARCHAR,
CUSTOMER_ID VARCHAR,
CUSTOMER_NAME VARCHAR,
CUSTOMER_EMAIL VARCHAR,
CHECK_IN_DATE DATE,
CHECK_OUT_DATE DATE,
ROOM_TYPE VARCHAR,
NUM_GUESTS INTEGER,
TOTAL_AMOUNT float,
CURRENCY VARCHAR,
BOOKING_STATUS VARCHAR
)

--- checking errors in table

SELECT customer_email FROM  Bronze_hotel_booking
where not customer_email like '%@%.%'
or customer_email is null

select total_amount from Bronze_hotel_booking
where try_to_Number(total_amount) < 0

select check_in_date,check_out_date from Bronze_hotel_booking
where try_to_date(check_out_date) < try_to_date(check_in_date)


select distinct BOOKING_STATUS from Bronze_hotel_booking


INSERT INTO SILVER_hotel_booking (
    booking_id, hotel_id, hotel_city, customer_id, customer_name,
    customer_email, check_in_date, check_out_date, room_type,
    num_guests, total_amount, currency, booking_status
)
SELECT
    booking_id,
    hotel_id,
    INITCAP(TRIM(hotel_city)) AS hotel_city,
    customer_id,
    INITCAP(TRIM(customer_name)) AS customer_name,
    CASE
        WHEN TRIM(customer_email) LIKE '%@%.%' THEN LOWER(TRIM(customer_email))
        ELSE NULL
    END AS customer_email,
    TRY_TO_DATE(NULLIF(TRIM(check_in_date::VARCHAR), '')) AS check_in_date,
    TRY_TO_DATE(NULLIF(TRIM(check_out_date::VARCHAR), '')) AS check_out_date,
    room_type,
    num_guests,
    ABS(TRY_TO_NUMBER(total_amount::VARCHAR, 12, 2)) AS total_amount,
    currency,
    CASE
        WHEN LOWER(TRIM(booking_status)) IN ('confirmeed', 'confirmed') THEN 'confirmed'
        ELSE LOWER(TRIM(booking_status))
    END AS booking_status
FROM Bronze_hotel_booking
WHERE TRY_TO_DATE(NULLIF(TRIM(check_in_date::VARCHAR), '')) IS NOT NULL
  AND TRY_TO_DATE(NULLIF(TRIM(check_out_date::VARCHAR), '')) IS NOT NULL
  AND TRY_TO_DATE(NULLIF(TRIM(check_out_date::VARCHAR), ''))
      >= TRY_TO_DATE(NULLIF(TRIM(check_in_date::VARCHAR), ''));
select *from SILVER_hotel_booking

--- checking duplicate
select booking_id,count(*) as numnber
from silver_hotel_booking
group by  booking_id
having count(*)>1


--gold table
--daily transaction

create table gold_agg_daily_booking as
select check_in_date as date,
Count(*) as total_booking,
sum(total_amount) as total_revenue
from silver_hotel_booking
group by check_in_date
order by date desc


create table gold_city_revenue as
select
hotel_city,
sum(total_amount) as total_revenue,
count(*) as total_booking,
from silver_hotel_booking
group by hotel_city
order by total_revenue desc


 

CREATE OR REPLACE TABLE GOLD_HOTEL_BOOKING AS
SELECT *
FROM SILVER_HOTEL_BOOKING;

select * from gold_city_revenue