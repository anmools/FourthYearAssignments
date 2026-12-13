Distributed Systems - Assignment
Electronic Fruit Market
Anmool Shah - C23304331


REQUIREMENTS
------------
The requirements to setup the market system are:
  - Java JDK 8 or later.
  - javac and java from the command line.
  - Windows command prompt.
There are no extra libraries or containers so you only need standard Java JDK to run it.


FILES
-----
Seller.java is the Seller node. It accepts buyer connections and keeps a list of buyers
and broadcasts messages to them.

The BuyerHandler.java is a thread on the seller. There is one thread per buyer and it
handles JOIN, LIST, BUY and LEAVE.

The Stock.java class is the shared stock that holds the current item, the amount left of
that item and how long left there is to buy it.

The SaleTimer.java class works as the background thread on the seller. It runs the sale
for 60 seconds then rotates what's on for sale in a cycle.

The Buyer.java class works as the buyer node and shows the menu to the buyer then sends
what commands the buyer picks to the seller.

The BuyerListener.java class is the background thread on the buyer. It prints messages
from the seller and doesn't clash with other threads.


INSTRUCTIONS
------------
1. Navigate to the Market folder in Command Prompt (you can also open up the Market
   folder in file explorer and type in cmd in the address bar to open the command
   prompt).

2. Compile all the files with the command:

       javac *.java

   This command creates the .class file for all the Java files.

3. Start the seller. In the same Command Prompt window run this command:

       java Seller 100

   100 is the seller's node ID and a port can be used as a second argument for example
   you can do java Seller 100 1234 but the default will be 1234.

   The seller shows that it has started and which item is for sale. Leave this window
   open.

4. Start the buyers. Open 4 or more Command Prompt windows in the Market folder, same
   in step 1 and start a buyer in each Command Prompt using these commands:

       java Buyer 1
       java Buyer 2
       java Buyer 3
       java Buyer 4

   The number at the end of each command is the buyer's nodeID. Each buyer must have a
   different nodeID because a duplicate ID will be rejected.

   If you were to try connect to a seller on a different computer you will have to add
   its IP address and port e.g. java Buyer 1 192.168.1.10 1234 but the defaults are
   localhost and 1234.

   Each buyer will join the market automatically and shows them what items are for sale.

5. Using a buyer.
   You will get three options: 1 - List, 2 - Buy, 3 - Leave.

   Option 1: List - Lists what items are for sale, the amount left in kg and the time
             left in seconds to buy it.
   Option 2: Buy - You will need to enter an amount you want to buy. It must be no more
             than the amount that is left.
   Option 3: Leave - Buyer will leave the market.

   Messages from the seller appear starting with SELLER>. The seller will let you know
   any confirmations of purchases, failures, other buyer's purchases, the amount of
   stock left, time left to purchase something and the new items for sale.

6. Stopping:
   Buyers must choose option 3 in the menu to stop.
   Sellers must press Ctrl+C in the seller's window.


CONFIGURATION
-------------
There's no need for any configuration as the seller's ID and each buyer's ID and the
seller's host and port are passed as command line arguments. I used the default ports
1234 and host localhost.