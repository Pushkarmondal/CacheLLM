import express from "express"
import chatRouter from "./index"

const app = express();
const PORT = 4007

app.use(express.json());

app.use("/", chatRouter)

app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
