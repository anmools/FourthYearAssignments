/*
This BuyerListener.java runs in the background on the buyer.
I based this on ChatClientThread from the W3 task 7 lab solution.
 */
import java.io.*;

/*
The thread waits for messages from the seller then prints them out.
We need this as the seller should be able to send updates at any time while the main thread waits on user input.
 */
class BuyerListener extends Thread {
    // messages coming from the seller
    private BufferedReader in;

    public BuyerListener(BufferedReader in) {
        this.in = in;
        // When the program ends the thread will stop automatically.
        setDaemon(true);
    }

    public void run() {
        try {
            String msg;
            // Here the code keeps reading and printing messages until the seller closes the connection.
            while ((msg = in.readLine()) != null)
                System.out.println("SELLER> " + msg);
        } catch (IOException e) {
            // Connection was closed as buyer left
        }
        // We're letting the user know they are no longer connected.
        System.out.println("Disconnected from seller.");
        System.exit(0);
    }
}