/*
The BuyerHandler.java is based on ClientThread.java from the W3 task 10 solution.
It runs on the seller so there's one of these threads for each buyer that's connected.
*/
import java.io.*;
import java.net.*;

class BuyerHandler extends Thread
{
   private Socket client;
   private Stock stock;
   private BufferedReader in;
   private PrintWriter out;
   // -1 until the buyer joins
   private int buyerId = -1;
   // true when the buyer joins
   private boolean joined = false;

   // The constructor to set up streams for reading and writing.
   public BuyerHandler(Socket socket, Stock stock)
   {
      client = socket;
      this.stock = stock;

      try
      {
         in = new BufferedReader(
                     new InputStreamReader(
                            client.getInputStream()));
         out = new PrintWriter(
                        client.getOutputStream(),true);
      }
      catch(IOException e)
      {
         e.printStackTrace();
      }
   }
   // Lets the seller check the buyer's ID
   public int getBuyerId()
   {
      return buyerId;
   }

   // This sends a message to the buyer. It's synchronised so that two threads can't send at the same time and mix their messages together.
   public synchronized void send(String message)
   {
      out.println(message);
   }

   // The original only understood 1 to take resource and 0 to quit but now it reads the market commands and does the matching action.
   public void run()
   {
      try
      {
         String request;
         // When it is null it means the buyer is disconnected
         while ((request = in.readLine()) != null)
         {
            // Split the command into words, e.g. "BUY 3" -> "BUY", "3"
            String[] parts = request.trim().split(" ");
            String command = parts[0].toUpperCase();

            if (command.equals("JOIN"))
            {
               // We're adding the buyer to the market. If the ID is already taken it tells the buyer and closes the connection.
               buyerId = Integer.parseInt(parts[1]);
               if (!Seller.register(this))
               {
                  send("ID " + buyerId + " is already in the market. Try again with another ID.");
                  buyerId = -1;
                  break;
               }
               joined = true;
               send("Welcome buyer " + buyerId + " to seller " + Seller.sellerId + "'s market.");
               send(stock.status());
            }
            // A buyer has to be joined before doing anything else
            else if (!joined)
               send("ERROR: join the market first.");
            // This line tells the buyer what's in stock, quantity of it and how much time left.
            else if (command.equals("LIST"))
               send(stock.status());
            // Buy the amount the buyer asks for
            else if (command.equals("BUY"))
               handleBuy(Integer.parseInt(parts[1]));
            // Buyer leaves.
            else if (command.equals("LEAVE"))
            {
               send("You have left the market.");
               break;
            }
            else
               send("ERROR: unknown command " + request);
         }
      }
      // The connection dropped
      catch(IOException e)
      {
         System.out.println("Buyer " + buyerId + " disconnected.");
      }
      // Incorrect command
      catch(Exception e)
      {
         send("ERROR: bad command.");
      }
      finally
      {
         // remove the buyer from the market and close the connection.
         Seller.unregister(this);
         try
         {
            System.out.println("Closing down connection...");
            client.close();
         }
         catch(IOException ioEx)
         {
            ioEx.printStackTrace();
         }
      }
   }

   /*
   This handles purchases.
   The purchase is locked so that two buyers cant buy the last few stock at the same time and the item cant change between checking for it and buying it.
   The amount left is sent to everyone in the correct order.
    */
   private void handleBuy(int amount)
   {
      synchronized (stock)
      {
         String item = stock.getItem();
         int left = stock.buy(amount);
         // Not enough left, or the sale has ended, it tells only this buyer
         if (left < 0)
         {
            send("FAILED: only " + stock.getAmountLeft() + " kg of " + item
               + " left (or the sale has ended).");
            return;
         }
         // When successful, print it on the seller and confirm to this buyer
         String sale = "Buyer " + buyerId + " bought " + amount + " kg of " + item + " from Seller" + Seller.sellerId;
         System.out.println(sale);
         send("CONFIRMED: " + sale);
         // tell every buyer how much is left, or that it's sold out.
         if (left == 0)
            Seller.broadcast(sale + ". " + item + " SOLD OUT.");
         else
            Seller.broadcast(sale + ". " + left + " kg left.");
      }
   }
}