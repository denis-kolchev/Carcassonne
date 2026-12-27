package carcassonne.control.state;

import java.util.HashMap;
import java.util.Map;

import carcassonne.control.GameUserInterface;
import carcassonne.control.snapshot.GameSnapshot;
import carcassonne.model.Round;
import carcassonne.model.ai.ArtificialIntelligence;
import carcassonne.model.grid.Grid;
import carcassonne.model.tile.TileStack;
import carcassonne.settings.GameSettings;

/**
 * State machine for the Carcassonne game state.
 * @author Timur Saglam
 */
public class StateMachine {
    private boolean abortRequested;
    private AbstractGameState currentState;
    private final Map<Class<? extends AbstractGameState>, AbstractGameState> stateMap;
    private final GameUserInterface userInterface;
    private final GameSettings settings;
    private final TileSelection tileSelection;
    private Round round;
    private TileStack tileStack;
    private Grid grid;
    private int transitionCount;
    private volatile GameSnapshot snapshot;

    /**
     * Creates a Carcassonne state machine.
     * @param userInterface is the user interface that presents the game.
     * @param playerAI is the employed AI for computer-controlled players.
     * @param settings are the game settings.
     */
    public StateMachine(GameUserInterface userInterface, ArtificialIntelligence playerAI, GameSettings settings) {
        this.userInterface = userInterface;
        this.settings = settings;
        snapshot = GameSnapshot.IDLE;
        tileSelection = new TileSelection();
        stateMap = new HashMap<>();
        currentState = new StateIdle(this, settings, userInterface, playerAI);
        registerState(currentState);
        registerState(new StateManning(this, settings, userInterface, playerAI));
        registerState(new StatePlacing(this, settings, userInterface, playerAI));
        registerState(new StateGameOver(this, settings, userInterface, playerAI));
    }

    /**
     * Returns the current game state.
     * @return that state.
     */
    public AbstractGameState getCurrentState() {
        return currentState;
    }

    /**
     * Returns the latest snapshot of the game. May be called from any thread.
     * @return the immutable snapshot.
     */
    public GameSnapshot getSnapshot() {
        return snapshot;
    }

    /**
     * Creates a new snapshot of the game, publishes it for {@link #getSnapshot()} and passes it to the user interface.
     */
    /* package-private */ void publishSnapshot() {
        snapshot = SnapshotFactory.create(currentState.getPhase(), round, grid, tileStack, tileSelection, settings);
        userInterface.stateChanged(snapshot);
    }

    /**
     * Returns the tile choice of human players, which all states share.
     * @return the tile selection.
     */
    /* package-private */ TileSelection getTileSelection() {
        return tileSelection;
    }

    /**
     * Schedules an asynchronous abort request, meaning the state machine aborts on the next state change. This method
     * should not be called on the state machine thread or executor service, as during AI vs. AI gameplay that request will
     * starve.
     * @param abortOnStateChange set true to schedule an abort request, set false to cancel it.
     */
    public void setAbortRequested(boolean abortOnStateChange) {
        abortRequested = abortOnStateChange;
    }

    /**
     * Registers a specific state with the state machine.
     * @param state is that state.
     */
    private void registerState(AbstractGameState state) {
        if (stateMap.put(state.getClass(), state) != null) {
            throw new IllegalArgumentException("Can't register two states of a kind.");
        }
    }

    /**
     * Changes the state of the state machine.
     * @param stateType specifies the target state to change to.
     */
    /* package-private */ void changeState(Class<? extends AbstractGameState> stateType) {
        int transition = ++transitionCount;
        currentState.exit();
        if (abortRequested && stateType == StatePlacing.class) {
            abortRequested = false;
            changeState(StateGameOver.class);
        } else {
            currentState = stateMap.get(stateType); // set new state
            if (currentState == null) {
                throw new IllegalStateException("State is not registered: " + stateType);
            }
            currentState.entry();
        }
        if (transition == transitionCount) { // the entry did not already change the state again, so the game waits now
            publishSnapshot();
        }
    }

    /**
     * Updates the round and the grid of every state after a new round has been started.
     * @param newRound is the new round.
     * @param tileStack is the new (and full) stack.
     * @param newGrid is the new (and empty) grid.
     */
    /* package-private */ void updateStates(Round newRound, TileStack tileStack, Grid newGrid) {
        round = newRound;
        this.tileStack = tileStack;
        grid = newGrid;
        userInterface.rebuildScoreboard(newRound.getPlayerCount());
        for (AbstractGameState state : stateMap.values()) {
            state.updateState(newRound, tileStack, newGrid);
        }
    }
}
