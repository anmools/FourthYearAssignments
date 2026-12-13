/* 
This is the Buyer.java. It is the buyer node for the electronic fruit market.
I based this work off of W3 task 10 lab solution.
 */
import java.io.*;
import java.net.*;

public class Buyer
{

	private static Socket link;
	private static BufferedReader in;
	private static PrintWriter out;
	private static BufferedReader keyboard;
	
	public static void main(String[] args) throws IOException
	{
		/*
		I changed the hard coded host and PORT. 
		The unique nodeID and the seller's host port comes from the command line now.
		This allows for multiple buyers from different machines.
		 */
		if (args.length < 1) {
		System.out.println("Usage: java Buyer <buyerID> [host] [port]");
		return;
	}
		int buyerId = Integer.parseInt(args[0]);
		String host = args.length > 1 ? args[1] : "localhost";
		int port = args.length > 2 ? Integer.parseInt(args[2]) : 1234;

		try
		{
			link = new Socket(host, port);
			in = new BufferedReader(
					new InputStreamReader(link.getInputStream()));
			out = new PrintWriter(link.getOutputStream(),true);

			keyboard = new BufferedReader(
						new InputStreamReader(System.in));

			/*
			I added this listener to allow the seller to send messages at any time instead of just as a response.
			A separate listener is used to print print them so the main thread is free to wait for keyboard input.
			 */
			BuyerListener listener = new BuyerListener(in);
			listener.start();
			// This is used to join the market with the buyer's unique ID
			out.println("JOIN " + buyerId);

			/*
			The original loop only allowed 0 (quit) or 1 (request).
			I changed it so now it works as a menu that sends the seller commands such as LIST, BUY and LEAVE.
			The main thread doesn't read from the socket and all the responses are returned by the BuyerListener thread.
			 */
			String choice;
			System.out.println("\n1 = List, 2 = Buy, 3 = Leave");
			while ((choice = keyboard.readLine()) != null) {
				choice = choice.trim();
				if (choice.equals("1")) {
					// Here we are listing the items that are for sale, how much are left and the time left to buy it.
					out.println("LIST");
				} else if (choice.equals("2")) {
					// Buy checks to make sure the amount is positive before sending it and then the seller checks it against how much is left.
					System.out.print("Enter amount (kg): ");
					try {
						int amount = Integer.parseInt(keyboard.readLine().trim());
						if (amount <= 0) System.out.println("Must be more than 0 ");
						else out.println("BUY " + amount);
					} catch (NumberFormatException e) {
						System.out.println("Enter a whole number ");
					}
				} else if (choice.equals("3")) {
					// Leave the market.
					out.println("LEAVE");
					break;
				} else {
					System.out.println("Invalid choice");
				}
				System.out.println("\n1 = List, 2 = Buy, 3 = Leave");
			}
		}
		catch(UnknownHostException uhEx)
		{
			System.out.println("\nHost ID not found!\n");
		}
		// Message to tell you if the seller isn't running.
		catch (ConnectException e) {
    	System.out.println("Could not connect. Check if seller is running.");
		}
		catch(IOException ioEx)
		{
			ioEx.printStackTrace();
		}
		finally
		{
			try
			{
				
				// Only close the socket if we connected. If the seller wasn't running then no socket was created so there's nothing to close.
				 
				if (link != null) link.close();
			}
			catch(IOException ioEx)
			{
				ioEx.printStackTrace();
			}
		}
	}
}


